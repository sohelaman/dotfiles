DESC="Python 3, pip, venv, virtualenv, pipx + uv"
DEPS="base"
mod_install() {
  install_group "Python" python3 python3-pip python3-venv python3-virtualenv python3-dev pipx
  # uv isn't packaged for trixie; a global pipx install keeps it out of the shared $HOME.
  if ! command -v uv >/dev/null 2>&1; then
    log "uv (pipx --global: /opt/pipx, /usr/local/bin)"
    "${SUDO[@]}" pipx install --global uv || record_missing "Python -> uv"
  fi
  command -v uv >/dev/null 2>&1 || record_missing "Python -> uv (not found on PATH)"
}
