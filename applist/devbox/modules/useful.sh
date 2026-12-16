DESC="CLI quality-of-life tools (bat eza fzf ripgrep fd zoxide gh ...)"
DEPS="base"
mod_install() {
  install_group "Useful tools" \
    busybox entr time vifm pass pinentry-curses jq bat eza fzf ripgrep ncdu httpie openssl \
    fd-find tree zoxide git-delta tig gh yq shellcheck direnv tealdeer rsync lsof strace \
    less man-db manpages bash-completion file diffutils patch procps passwd \
    hyperfine du-dust duf
  alias_bin batcat bat
  alias_bin du-dust dust
  alias_bin fdfind fd
  # glow: upstream prebuilt release (Debian's 2.0.0 lags and reports "version unknown")
  if have_pkg glow; then
    log "Removing Debian glow package (replaced by the upstream release)"
    "${APT[@]}" remove glow || warn "could not remove the Debian glow package"
  fi
  _useful_releases
}
_useful_releases() {
  gh_release charmbracelet/glow '^glow_[0-9.]+_Linux_x86_64\.tar\.gz$' glow || true
}
mod_update() { GH_UPDATE=1 _useful_releases; }
