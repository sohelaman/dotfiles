DESC="CLI quality-of-life tools (bat eza fzf ripgrep fd zoxide gh ...)"
DEPS="base"
mod_install() {
  install_group "Useful tools" \
    busybox entr time vifm pass pinentry-curses jq bat eza fzf ripgrep ncdu httpie openssl \
    fd-find tree zoxide git-delta tig gh yq shellcheck direnv tealdeer rsync lsof strace \
    less man-db manpages bash-completion file diffutils patch procps passwd \
    glow hyperfine du-dust duf
  alias_bin batcat bat
  alias_bin du-dust dust
  alias_bin fdfind fd
}
