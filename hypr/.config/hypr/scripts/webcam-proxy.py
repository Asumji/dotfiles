#!/usr/bin/env python3
"""Virtual webcam ("Webcam Proxy") that only turns the real webcam on while an app uses it.

Discord reads many webcams uncompressed, which is slow over USB. This reads the webcam's
compressed format (MJPG) with ffmpeg and offers it as a normal camera through v4l2loopback.

The script holds the virtual camera open the whole time, so apps always list it (an unused
loopback device doesn't look like a camera to them). v4l2loopback reports when an app starts
and stops streaming from it, and ffmpeg (and with it the real webcam) only runs in between.
While nothing uses the camera, the script just sleeps.

New Discord versions list the cameras PipeWire knows. WirePlumber looks at a camera only once,
when it finds it, so this has to feed the virtual camera before WirePlumber starts: the service
tells systemd when it's ready, and WirePlumber waits for that.

    webcam-proxy.py           run (systemd user service webcam-proxy.service)

Settings (environment variables, e.g. with: systemctl --user edit webcam-proxy.service):
    WEBCAM_DEVICE    real webcam, default: the first one in /dev/v4l/by-id
    WEBCAM_SIZE      default 1280x720
    WEBCAM_FPS       default 30
    WEBCAM_FORMAT    format read from the webcam, default mjpeg

Needs the v4l2loopback module: system/etc/modprobe.d/v4l2loopback.conf
"""
import errno
import fcntl
import glob
import os
import select
import socket
import struct
import subprocess
import time

CARD_LABEL = "Webcam Proxy"           # card_label in system/etc/modprobe.d/v4l2loopback.conf
WEBCAM = os.environ.get("WEBCAM_DEVICE", "")
WIDTH, HEIGHT = map(int, os.environ.get("WEBCAM_SIZE", "1280x720").split("x"))
FPS = int(os.environ.get("WEBCAM_FPS", "30"))
FORMAT = os.environ.get("WEBCAM_FORMAT", "mjpeg")

LINGER = 2.0                          # seconds the webcam stays on after the last use (preview -> call)
STARTUP_WAIT = 5.0                    # longest time WirePlumber (so audio too) waits for this at login
RETRY = 3.0                           # seconds between attempts if the webcam can't be read
BLACK_INTERVAL = 0.1                  # black frames until the webcam delivers its first picture

FRAME_SIZE = WIDTH * HEIGHT * 3 // 2  # YUV 4:2:0
BLACK = b"\x10" * (WIDTH * HEIGHT) + b"\x80" * (FRAME_SIZE - WIDTH * HEIGHT)

# From linux/videodev2.h and v4l2loopback.c (64 bit)
VIDIOC_S_FMT = 0xC0D05605
VIDIOC_S_PARM = 0xC0CC5616
VIDIOC_DQEVENT = 0x80885659
VIDIOC_SUBSCRIBE_EVENT = 0x4020565A
BUF_TYPE_VIDEO_OUTPUT = 2
FIELD_NONE = 1
COLORSPACE_SRGB = 8
EVENT_CLIENT_USAGE = 0x08000000 + 0x08E00000 + 1
EVENT_SUB_SEND_INITIAL = 1


def log(*args):
    print("webcam-proxy:", *args, flush=True)


def notify_ready():
    """Tell systemd (Type=notify) that WirePlumber may start now."""
    path = os.environ.pop("NOTIFY_SOCKET", None)
    if path:
        with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as s:
            s.connect("\0" + path[1:] if path.startswith("@") else path)
            s.send(b"READY=1")


def find_loopback():
    """/dev/videoN of the virtual camera, or None if the module isn't loaded."""
    for path in glob.glob("/sys/class/video4linux/video*/name"):
        with open(path) as f:
            if f.read().strip() == CARD_LABEL:
                return "/dev/" + path.split("/")[4]
    return None


def find_webcam():
    """The real webcam. Virtual cameras never show up in by-id."""
    if WEBCAM:
        return WEBCAM
    cams = sorted(glob.glob("/dev/v4l/by-id/*-video-index0"))
    return cams[0] if cams else None


def open_loopback(path):
    """Open the virtual camera as its producer and subscribe to its usage events."""
    fd = os.open(path, os.O_RDWR | os.O_NONBLOCK)
    try:
        fmt = bytearray(208)
        struct.pack_into("I4x7I", fmt, 0, BUF_TYPE_VIDEO_OUTPUT, WIDTH, HEIGHT,
                         int.from_bytes(b"YU12", "little"), FIELD_NONE, WIDTH, FRAME_SIZE,
                         COLORSPACE_SRGB)
        fcntl.ioctl(fd, VIDIOC_S_FMT, fmt)
        got = struct.unpack_from("I4x3I", fmt)[1:3]
        if got != (WIDTH, HEIGHT):
            raise OSError(errno.EINVAL, f"virtual camera is locked to {got[0]}x{got[1]}")
        parm = bytearray(204)
        struct.pack_into("5I", parm, 0, BUF_TYPE_VIDEO_OUTPUT, 0, 0, 1, FPS)
        fcntl.ioctl(fd, VIDIOC_S_PARM, parm)
        fcntl.ioctl(fd, VIDIOC_SUBSCRIBE_EVENT,
                    struct.pack("8I", EVENT_CLIENT_USAGE, 0, EVENT_SUB_SEND_INITIAL, 0, 0, 0, 0, 0))
        os.write(fd, BLACK)           # the first frame makes it count as a camera for apps
    except OSError:
        os.close(fd)
        raise
    return fd


def read_usage(fd, in_use):
    """Take all waiting events, return whether an app is streaming now."""
    while True:
        event = bytearray(136)
        try:
            fcntl.ioctl(fd, VIDIOC_DQEVENT, event)
        except OSError as e:
            if e.errno in (errno.ENOENT, errno.EAGAIN):
                return in_use
            raise
        kind, count = struct.unpack_from("I4xI", event)
        if kind == EVENT_CLIENT_USAGE:
            in_use = count > 0


class Webcam:
    """ffmpeg reading the real webcam into a pipe, one raw frame after the other."""

    def __init__(self, path):
        self.proc = subprocess.Popen(
            ["ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error", "-fflags", "nobuffer",
             "-f", "v4l2", "-input_format", FORMAT, "-video_size", f"{WIDTH}x{HEIGHT}",
             "-framerate", str(FPS), "-i", path,
             "-pix_fmt", "yuv420p", "-s", f"{WIDTH}x{HEIGHT}", "-f", "rawvideo", "-"],
            stdout=subprocess.PIPE, bufsize=0)
        self.fd = self.proc.stdout.fileno()
        os.set_blocking(self.fd, False)
        self.buffer = bytearray(FRAME_SIZE)
        self.filled = 0

    def read(self):
        """A complete frame, None if there's no complete one yet. EOFError when ffmpeg ended."""
        while self.filled < FRAME_SIZE:
            n = self.proc.stdout.readinto(memoryview(self.buffer)[self.filled:])
            if n is None:
                return None
            if n == 0:
                raise EOFError
            self.filled += n
        self.filled = 0
        return self.buffer

    def stop(self):
        self.proc.kill()              # nothing to finish: it only writes to our pipe
        self.proc.wait()
        self.proc.stdout.close()


def relay(fd):
    webcam = None
    in_use = False
    got_picture = False
    stop_at = retry_at = black_at = 0.0
    poller = select.poll()
    poller.register(fd, select.POLLPRI)

    def stop_webcam():
        nonlocal webcam
        poller.unregister(webcam.fd)
        webcam.stop()
        webcam = None
        os.write(fd, BLACK)           # don't show the last picture to the next app

    try:
        while True:
            now = time.monotonic()
            if in_use and not webcam and now >= retry_at:
                path = find_webcam()
                retry_at = now + RETRY
                if path:
                    log("in use, webcam on:", path)
                    webcam = Webcam(path)
                    got_picture = False
                    poller.register(webcam.fd, select.POLLIN)
                else:
                    log("in use, but no webcam found")
            if webcam and not in_use and now >= stop_at:
                stop_webcam()
                log("not in use, webcam off")
            if in_use and not got_picture and now >= black_at:
                os.write(fd, BLACK)   # keeps apps from giving up while the webcam starts
                black_at = now + BLACK_INTERVAL

            if in_use:
                timeout = (RETRY if got_picture else BLACK_INTERVAL) * 1000
            elif webcam:
                timeout = max(0.0, stop_at - now) * 1000 + 1
            else:
                timeout = None        # idle: sleep until an app starts streaming

            for ready, _ in poller.poll(timeout):
                if ready == fd:
                    was_in_use, in_use = in_use, read_usage(fd, in_use)
                    if was_in_use and not in_use:
                        stop_at = time.monotonic() + LINGER
                    elif in_use and not was_in_use and not webcam:
                        got_picture = False
                        retry_at = 0.0
                elif webcam and ready == webcam.fd:
                    try:
                        frame = webcam.read()
                    except EOFError:
                        log("webcam stopped (unplugged, or used by another app?)")
                        stop_webcam()
                        got_picture = False
                        retry_at = time.monotonic() + RETRY
                        continue
                    if frame:
                        os.write(fd, frame)
                        got_picture = True
    finally:
        if webcam:
            webcam.stop()


def main():
    problem = None
    deadline = time.monotonic() + STARTUP_WAIT
    while True:                       # wait for the module, or for another producer to go away
        path = find_loopback()
        try:
            if not path:
                raise OSError(errno.ENODEV, "v4l2loopback isn't loaded (sudo modprobe v4l2loopback)")
            fd = open_loopback(path)
            break
        except OSError as e:
            if str(e) != problem:     # log every problem once
                problem = str(e)
                log(f"waiting for the virtual camera: {problem}")
            # At login the access rights can come a moment later, so try again quickly at first.
            # Without the module there's nothing to wait for: don't hold up WirePlumber.
            if path and time.monotonic() < deadline:
                time.sleep(0.2)
            else:
                notify_ready()
                time.sleep(5)
    log(f"{path} is ready ({WIDTH}x{HEIGHT}, {FPS} fps)")
    notify_ready()
    relay(fd)


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
