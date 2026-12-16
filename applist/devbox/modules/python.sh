DESC="Python 3, pip, venv, virtualenv, pipx + uv, ruff, mypy"
DEPS="base"
mod_install() {
  install_group "Python" python3 python3-pip python3-venv python3-virtualenv python3-dev pipx
  # uv/ruff aren't packaged for trixie (and Debian's mypy lags); global pipx installs keep them
  # out of the shared $HOME.
  local t
  for t in uv ruff mypy; do
    if ! command -v "$t" >/dev/null 2>&1; then
      log "$t (pipx --global: /opt/pipx, /usr/local/bin)"
      "${SUDO[@]}" pipx install --global "$t" || record_missing "Python -> $t"
    fi
    command -v "$t" >/dev/null 2>&1 || record_missing "Python -> $t (not found on PATH)"
  done
}
# devbox python update — upgrade the global pipx tools
mod_update() { "${SUDO[@]}" pipx upgrade-all --global || warn "pipx upgrade-all failed"; }
