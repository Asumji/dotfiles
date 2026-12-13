#!/usr/bin/env bash
# Post-save script for Noctalia's screen recorder (Settings → Plugins → Screen Recorder →
# Post-save Script): cuts the first 1.5 s off every new recording, where gpu-screen-recorder's
# audio still stutters while it starts up.
#
#   recording-trim.sh FILE [regular|replay]   (what gpu-screen-recorder passes)
#   recording-trim.sh                         trims the newest file in ~/Videos/Recordings
#
# A frame-exact cut needs re-encoding (keyframes are ~2 s apart): done on the GPU (NVENC) at
# high quality, falling back to the CPU. Audio is copied. The file is replaced only if that
# worked; problems are logged to ~/.cache/recording-trim.log.

set -uo pipefail

CUT=1.5   # seconds to cut off at the start (the startup stutter lasted until ~1.3 s in tests)
LOG="${XDG_CACHE_HOME:-$HOME/.cache}/recording-trim.log"
mkdir -p "$(dirname "$LOG")"

file="${1:-}"
type="${2:-regular}"
if [[ -z "$file" ]]; then
    file=$(ls -t "$HOME"/Videos/Recordings/* 2>/dev/null | head -1)
fi
[[ -f "$file" ]] || { echo "$(date '+%F %T') no recording found: '${file}'" >> "$LOG"; exit 0; }

# Replays are saved from the middle of a running recording: nothing to cut there
[[ "$type" == replay ]] && exit 0

# Too short to cut?
duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$file" 2>/dev/null)
awk -v d="${duration:-0}" -v c="$CUT" 'BEGIN { exit !(d > c + 1) }' || exit 0

dir=$(dirname "$file") base=$(basename "$file")
tmp="$dir/.trimming-$base"
codec=$(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name -of csv=p=0 "$file")
case "$codec" in
    hevc) gpu=hevc_nvenc cpu=(libx265 -crf 20 -preset veryfast) ;;
    av1)  gpu=av1_nvenc  cpu=(libsvtav1 -crf 30 -preset 8) ;;
    *)    gpu=h264_nvenc cpu=(libx264 -crf 18 -preset veryfast) ;;
esac
extra=()
[[ "${base,,}" == *.mp4 || "${base,,}" == *.mov ]] && extra=(-movflags +faststart)

encode() {   # encode VIDEO-CODEC-ARGS...
    ffmpeg -hide_banner -loglevel error -y -ss "$CUT" -i "$file" -map 0 \
        -c:v "$@" -c:a copy "${extra[@]}" "$tmp" 2>> "$LOG"
}

if encode "$gpu" -preset p5 -rc vbr -cq 19 -b:v 0 || encode "${cpu[@]}"; then
    touch -r "$file" "$tmp"              # keep the recording's date
    mv -f "$tmp" "$file"
else
    echo "$(date '+%F %T') trimming failed, kept the original: $file" >> "$LOG"
    rm -f "$tmp"
fi
