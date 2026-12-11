DESC="Go (from trixie-backports)"
DEPS="base"
mod_install() {
  log "Go (trixie-backports)"
  apt_refresh
  "${APT[@]}" install -t trixie-backports golang-go || warn "apt reported errors for: Go"
  have_pkg golang-go || record_missing "Go -> golang-go"
}
