DESC="Your own apt packages, tracked in extras.list"
DEPS="base"
LIST="$DEVBOX_DIR/extras.list"

extras_pkgs() { [[ -f "$LIST" ]] && sed -E 's/#.*//' "$LIST" | xargs -n1 || true; }

# devbox extras  — install everything in extras.list
mod_install() {
  local -a p; mapfile -t p < <(extras_pkgs)
  (( ${#p[@]} )) || { info "extras.list is empty"; return 0; }
  install_group "Extras (extras.list)" "${p[@]}"
}
# devbox extras add <pkg>...  — install now and remember in extras.list
mod_add() {
  local p; (( $# )) || die "usage: devbox extras add <apt-package>..."
  [[ -f "$LIST" ]] || printf '# One apt package per line (managed by `devbox extras add`)\n' > "$LIST"
  for p in "$@"; do
    [[ "$p" =~ ^[a-z0-9][a-z0-9.+-]*$ ]] || die "invalid package name '$p'"
    extras_pkgs | grep -qx "$p" || echo "$p" >> "$LIST"
  done
  install_group "Extras: $*" "$@"
}
# devbox extras remove <pkg>...  — uninstall and forget
mod_remove() {
  local p; (( $# )) || die "usage: devbox extras remove <apt-package>..."
  for p in "$@"; do
    [[ "$p" =~ ^[a-z0-9][a-z0-9.+-]*$ ]] || die "invalid package name '$p'"
    sed -i -E "/^[[:space:]]*$(printf '%s' "$p" | sed 's/[.+]/\\&/g')[[:space:]]*(#.*)?$/d" "$LIST" 2>/dev/null || true
  done
  "${APT[@]}" remove "$@"
}
