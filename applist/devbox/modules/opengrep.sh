DESC="Opengrep static analysis (SAST) — release binary from GitHub"
DEPS="base"
# devbox opengrep           install if missing
# devbox opengrep update    fetch the newest (or OPENGREP_VERSION) release
_opengrep_fetch() {
  local arch asset url tmp
  case "$(uname -m)" in
    x86_64)  arch=x86 ;;
    aarch64) arch=aarch64 ;;
    *) record_missing "Opengrep -> unsupported arch $(uname -m)"; return 1 ;;
  esac
  asset="opengrep_linux_$arch"
  if [[ "$OPENGREP_VERSION" == latest ]]; then
    url="https://github.com/opengrep/opengrep/releases/latest/download/$asset"
  else
    url="https://github.com/opengrep/opengrep/releases/download/${OPENGREP_VERSION}/$asset"
  fi
  log "Opengrep ($OPENGREP_VERSION)"
  tmp="$(mktemp -d)"
  if ! curl -fsSL --proto '=https' --tlsv1.2 "$url" -o "$tmp/$asset"; then
    rm -rf "$tmp"; record_missing "Opengrep -> download failed ($url)"; return 1
  fi
  # No checksum is published (only cosign signatures); at least make sure we got an ELF binary.
  if [[ "$(head -c4 "$tmp/$asset" | od -An -c | tr -d ' ')" != '177ELF' ]]; then
    rm -rf "$tmp"; record_missing "Opengrep -> downloaded file is not an ELF binary"; return 1
  fi
  install_file "$tmp/$asset" /usr/local/bin/opengrep 0755
  rm -rf "$tmp"
}
mod_install() {
  if [[ -x /usr/local/bin/opengrep ]]; then info "opengrep already installed (devbox opengrep update to refresh)"; return 0; fi
  _opengrep_fetch || return 0
  command -v opengrep >/dev/null 2>&1 || record_missing "Opengrep -> opengrep (not found)"
}
mod_update() { _opengrep_fetch || return 0; }
