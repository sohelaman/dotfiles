#!/usr/bin/env bash
# Shared configuration + helpers. Sourced by bin `devbox` and by every module.
# Precedence for settings: environment > devbox.conf > defaults below.

: "${DEVBOX_DIR:?DEVBOX_DIR must be set}"
# shellcheck disable=SC1091
[[ -f "$DEVBOX_DIR/devbox.conf" ]] && source "$DEVBOX_DIR/devbox.conf"

# ----------------------------- Configuration ---------------------------------
: "${PHP_VERSIONS:=8.6 8.5 8.4 8.3 8.2 8.1 8.0 7.4 7.3 7.2 7.1 7.0 5.6}"
: "${PHP_EXTENSIONS:=cli common dev mysql pgsql sqlite3 opcache mbstring xml gd intl bcmath soap ldap zip curl readline redis igbinary json openswoole}"
: "${DEFAULT_PHP:=8.5}"
: "${JAVA_VERSIONS:=8 21 25}"
: "${DEFAULT_JDK:=25}"
: "${DOTNET_SDKS:=10.0 8.0}"
: "${NODE_MAJOR:=24}"
: "${NPM_GLOBALS:=yarn pnpm typescript gulp-cli grunt-cli webpack webpack-cli parcel sv @angular/cli}"
: "${ENABLE_NONFREE:=yes}"
: "${INSTALL_XDEBUG:=yes}"
: "${DEBIAN_MIRROR:=http://deb.debian.org/debian}"
: "${DEFAULT_LOCALE:=en_US.UTF-8}"
: "${DEFAULT_MODULES:=base locale common useful monitoring network build db-clients oracle mssql php composer node lua go ruby prolog python rust opengrep security api java dotnet fonts extras shell-env}"

MODULES_DIR="$DEVBOX_DIR/modules"
STATE_DIR=/var/lib/devbox
KEYRINGS=/etc/apt/keyrings
# Old PHP/PECL sources predate GCC 14, which made these warnings hard errors.
PECL_CFLAGS="-O2 -Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types -Wno-error=int-conversion"

# Until the locale exists, use Debian's built-in UTF-8 one so a host LANG forwarded by
# distrobox doesn't cause "cannot change locale" warnings from apt/perl.
if locale -a 2>/dev/null | grep -qix "${DEFAULT_LOCALE//UTF-8/utf8}\|$DEFAULT_LOCALE"; then
  export LANG="$DEFAULT_LOCALE" LC_ALL="$DEFAULT_LOCALE"
else
  export LANG=C.UTF-8 LC_ALL=C.UTF-8
fi

if [[ $EUID -eq 0 ]]; then SUDO=(); else SUDO=(sudo); fi
APT=( "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive ACCEPT_EULA=Y apt-get -y -q
      --no-install-recommends -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold )

STAMP="${STAMP:-$(date +%Y%m%d-%H%M%S)}"
LOG_FILE="${LOG_FILE:-/tmp/devbox-${STAMP}.log}"
MISSING_FILE="${MISSING_FILE:-/tmp/devbox-${STAMP}.missing}"
FAILED_FILE="${FAILED_FILE:-/tmp/devbox-${STAMP}.failed}"
export STAMP LOG_FILE MISSING_FILE FAILED_FILE

# ------------------------------- Output --------------------------------------
log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[1;33m[WARN]\033[0m %s\n' "$*"; }
err()  { printf '\033[1;31m[ERR ]\033[0m %s\n' "$*" >&2; }
die()  { err "$*"; exit 1; }
record_missing() { echo "$*" >> "$MISSING_FILE"; }

# ------------------------------- Versions ------------------------------------
norm_php() { local v="${1//./}"; echo "${v:0:1}.${v:1}"; }   # 84 | 8.4 -> 8.4
php_wanted_versions() {  # PHP_VERSIONS (string) -> normalised, one per line
  local v; for v in $PHP_VERSIONS; do norm_php "$v"; done
}

# ------------------------------- State ---------------------------------------
# Root-owned marker files: modules/<name> (module ran OK), kv/<key> (remembered choices).
state_init() { [[ -d "$STATE_DIR/modules" && -d "$STATE_DIR/kv" ]] || "${SUDO[@]}" install -d -m 0755 "$STATE_DIR/modules" "$STATE_DIR/kv"; }
is_done()    { [[ -e "$STATE_DIR/modules/$1" ]]; }
mark_done()  { state_init; "${SUDO[@]}" touch "$STATE_DIR/modules/$1"; }
state_get()  { cat "$STATE_DIR/kv/$1" 2>/dev/null || true; }
state_set()  { state_init; printf '%s\n' "$2" | "${SUDO[@]}" tee "$STATE_DIR/kv/$1" >/dev/null; }

# ------------------------------- apt -----------------------------------------
APT_STAMP="$STATE_DIR/apt-updated"
APT_DIRTY="$STATE_DIR/apt-dirty"
apt_mark_dirty() { state_init; "${SUDO[@]}" touch "$APT_DIRTY"; }

# apt_refresh [force] — `apt-get update` only when a repo changed or the lists are > 1 day old.
apt_refresh() {
  if [[ "${1:-}" != force && ! -e "$APT_DIRTY" && -e "$APT_STAMP" \
        && -z "$(find "$APT_STAMP" -mmin +1440 2>/dev/null)" ]]; then
    return 0
  fi
  log "apt update"
  "${APT[@]}" update || warn "apt update reported errors — a repository may be unreachable or mis-signed"
  state_init; "${SUDO[@]}" touch "$APT_STAMP"; "${SUDO[@]}" rm -f "$APT_DIRTY"
}

have_pkg() { [[ "$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null)" == "install ok installed" ]]; }
pkg_available() {
  local c
  apt_refresh
  c="$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2}')"
  [[ -n "$c" && "$c" != "(none)" ]]
}
# pick <pkg> [alt...] -> first package name that exists (falls back to the first)
pick() {
  local p
  for p in "$@"; do pkg_available "$p" && { echo "$p"; return 0; }; done
  echo "$1"
}
# apt_install <pkg...> -> installs what is missing and exists; apt is all-or-nothing, so retry
# one by one on failure. A no-op (no apt call at all) when everything is already installed.
apt_install() {
  local p; local -a todo=() ok=()
  for p in "$@"; do have_pkg "$p" || todo+=("$p"); done
  (( ${#todo[@]} )) || return 0
  for p in "${todo[@]}"; do pkg_available "$p" && ok+=("$p"); done
  (( ${#ok[@]} )) || return 0
  "${APT[@]}" install "${ok[@]}" && return 0
  warn "Batch install failed — retrying packages individually"
  for p in "${ok[@]}"; do "${APT[@]}" install "$p" || true; done
  return 1
}
# install_group <label> <pkg...> -> installs, records anything that did not land
install_group() {
  local label="$1" p; shift
  log "$label"
  apt_install "$@" || warn "apt reported errors for: $label"
  for p in "$@"; do have_pkg "$p" || record_missing "$label -> $p"; done
}

# ------------------------------- Files ---------------------------------------
fetch() { curl -fsSL --proto '=https' --tlsv1.2 "$1" | "${SUDO[@]}" tee "$2" >/dev/null; }  # fetch <url> <dest>
write_file() { printf '%s\n' "$2" | "${SUDO[@]}" tee "$1" >/dev/null; }                      # write_file <path> <content>
# write_if_changed <path> <content> -> returns 0 if it wrote, 1 if already identical
write_if_changed() {
  if [[ -f "$1" && "$(cat "$1")" == "$2" ]]; then return 1; fi
  write_file "$1" "$2"
}
# install_file <src> <dest> [mode] -> root-owned copy
install_file() { "${SUDO[@]}" install -D -m "${3:-0644}" "$1" "$2"; }

# Debian renames a few binaries; provide the familiar names.
alias_bin() {  # alias_bin <debian-name> <usual-name>
  if command -v "$1" >/dev/null 2>&1 && ! command -v "$2" >/dev/null 2>&1; then
    "${SUDO[@]}" ln -sf "$(command -v "$1")" "/usr/local/bin/$2"
  fi
}

# ------------------------------- Modules -------------------------------------
module_file() {
  [[ "$1" =~ ^[a-z0-9-]+$ && -f "$MODULES_DIR/$1.sh" ]] || return 1
  echo "$MODULES_DIR/$1.sh"
}
module_list() { local f; for f in "$MODULES_DIR"/*.sh; do f="${f##*/}"; echo "${f%.sh}"; done; }
module_meta() {  # module_meta <name> <DESC|DEPS>
  ( DESC="" DEPS=""; source "$(module_file "$1")"; printf '%s' "${!2}" )
}

# Libraries that modules use
# shellcheck disable=SC1091
source "$DEVBOX_DIR/lib/repos.sh"
# shellcheck disable=SC1091
source "$DEVBOX_DIR/lib/php.sh"
# shellcheck disable=SC1091
source "$DEVBOX_DIR/lib/github.sh"
