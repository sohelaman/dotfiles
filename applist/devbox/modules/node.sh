DESC="Node.js (NodeSource, NODE_MAJOR) + global npm tools (NPM_GLOBALS)"
DEPS="base"
# devbox node [major|debian]  — install, or switch/upgrade to another NodeSource major
mod_install() {
  [[ $# -gt 0 ]] && NODE_MAJOR="$1"
  ensure_repo nodesource
  if [[ "$NODE_MAJOR" == "debian" ]]; then
    install_group "Node.js (Debian)" nodejs npm
  else
    apt_refresh
    install_group "Node.js $NODE_MAJOR (NodeSource, includes npm)" nodejs
    # install_group skips an already-installed nodejs; upgrade it if the repo major changed
    "${APT[@]}" install --only-upgrade nodejs || true
  fi
  command -v npx >/dev/null 2>&1 || record_missing "Node -> npx (not found; npm package missing?)"
  mod_npm $NPM_GLOBALS
}
# devbox node npm <pkg>...  — install global npm packages into /usr/local
mod_npm() {
  (( $# )) || return 0
  log "npm global: $*"
  "${SUDO[@]}" /usr/bin/npm install -g --prefix /usr/local --no-fund --loglevel=error "$@"
}
