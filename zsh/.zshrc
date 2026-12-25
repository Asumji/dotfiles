typeset -U path
path=(~/.local/bin ~/.spicetify $path)
# Created by newuser for 5.9.2
source /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme
source ~/.config/.zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

fastfetch

alias nv="nvim"
alias ll="ls -la"
alias py="python3"
alias python="python3"
alias shortcuts="$HOME/dotfiles/scripts/keybinds.sh"   # all Hyprland keybinds (shortcuts <text> filters)
alias desktops="$HOME/.config/hypr/scripts/desktop.sh list"   # virtual desktops and their windows
mount_windows() {
	sudo umount -l /mnt/windows
	sudo mount -a
	ls /mnt/windows
}
alias mntWin="mount_windows"
start_tailscale() {
    sudo systemctl start tailscaled
    sudo tailscale up
}
alias sTailscale="start_tailscale"
alias sshHSM="ssh root@159.195.24.119"

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh
