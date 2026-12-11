#!/usr/bin/env bash
# APT repositories. Each is added on demand by `ensure_repo <name>` (idempotent), so a module
# only pulls in the repos it needs. Set REPO_FORCE=1 to re-download signing keys.
# Third-party repos are pinned so they can only supply the packages we want from them.

setup_debian_sources() {
  local comps="main"
  [[ "$ENABLE_NONFREE" == "yes" ]] && comps="main contrib non-free non-free-firmware"
  log "Debian sources: $DEBIAN_MIRROR ($comps) + backports"
  if write_if_changed /etc/apt/sources.list.d/debian.sources "# Managed by devbox
Types: deb
URIs: $DEBIAN_MIRROR
Suites: trixie trixie-updates trixie-backports
Components: $comps
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg

Types: deb
URIs: http://security.debian.org/debian-security
Suites: trixie-security
Components: $comps
Signed-By: /usr/share/keyrings/debian-archive-keyring.gpg"; then apt_mark_dirty; fi
  "${SUDO[@]}" rm -f /etc/apt/sources.list   # older images; everything is in debian.sources now
  write_if_changed /etc/apt/apt.conf.d/90devbox 'Acquire::Queue-Mode "access";
Acquire::Retries "3";' || true
}

# The allow record comes first: apt uses the first matching specific pin.
pin_origin() {  # pin_origin <name> <host> <package globs>
  write_if_changed "/etc/apt/preferences.d/$1" "# Managed by devbox
Package: $3
Pin: origin $2
Pin-Priority: 500

Package: *
Pin: origin $2
Pin-Priority: -1" || true
}

# repo_key <url> <dest> — download a signing key unless present (or REPO_FORCE)
repo_key() {
  if [[ -s "$2" && -z "${REPO_FORCE:-}" ]]; then return 0; fi
  fetch "$1" "$2"; apt_mark_dirty
}
# repo_source <name> <content> — write a deb822 source file, flag apt for update on change
repo_source() {
  if write_if_changed "/etc/apt/sources.list.d/$1.sources" "$2"; then apt_mark_dirty; fi
}

# Sury: the de-facto source of every PHP version for Debian. Not pinned: it also ships the
# library builds those PHP packages are linked against.
repo_sury() {
  "${SUDO[@]}" install -d -m 0755 "$KEYRINGS"
  if [[ ! -f /usr/share/keyrings/debsuryorg-archive-keyring.gpg || -n "${REPO_FORCE:-}" ]]; then
    log "Adding Sury PHP repository"
    local tmp; tmp="$(mktemp -d)"
    curl -fsSL --proto '=https' https://packages.sury.org/debsuryorg-archive-keyring.deb -o "$tmp/sury.deb"
    "${SUDO[@]}" dpkg -i "$tmp/sury.deb"
    rm -rf "$tmp"; apt_mark_dirty
  fi
  repo_source php-sury 'Types: deb
URIs: https://packages.sury.org/php/
Suites: trixie
Components: main
Signed-By: /usr/share/keyrings/debsuryorg-archive-keyring.gpg'
}

repo_adoptium() {
  "${SUDO[@]}" install -d -m 0755 "$KEYRINGS"
  repo_key https://packages.adoptium.net/artifactory/api/gpg/key/public "$KEYRINGS/adoptium.asc"
  repo_source adoptium "Types: deb
URIs: https://packages.adoptium.net/artifactory/deb
Suites: trixie
Components: main
Signed-By: $KEYRINGS/adoptium.asc"
  pin_origin adoptium packages.adoptium.net 'temurin-* adoptium-*'
}

# Follows $NODE_MAJOR: changing it rewrites the source, so `devbox node 26` upgrades cleanly.
repo_nodesource() {
  "${SUDO[@]}" install -d -m 0755 "$KEYRINGS"
  if [[ "$NODE_MAJOR" == "debian" ]]; then
    "${SUDO[@]}" rm -f /etc/apt/sources.list.d/nodesource.sources /etc/apt/preferences.d/nodesource
    return 0
  fi
  repo_key https://deb.nodesource.com/gpgkey/nodesource-repo.gpg.key "$KEYRINGS/nodesource.asc"
  repo_source nodesource "Types: deb
URIs: https://deb.nodesource.com/node_${NODE_MAJOR}.x
Suites: nodistro
Components: main
Signed-By: $KEYRINGS/nodesource.asc"
  pin_origin nodesource deb.nodesource.com 'nodejs'
}

# Microsoft: .NET SDKs + ODBC driver + sqlcmd (scoped to exactly those).
repo_microsoft() {
  "${SUDO[@]}" install -d -m 0755 "$KEYRINGS"
  # The Debian 13 repo is signed with Microsoft's 2025 key, not the older microsoft.asc.
  repo_key https://packages.microsoft.com/keys/microsoft-2025.asc "$KEYRINGS/microsoft.asc"
  repo_source microsoft-prod "Types: deb
URIs: https://packages.microsoft.com/debian/13/prod
Suites: trixie
Components: main
Signed-By: $KEYRINGS/microsoft.asc"
  pin_origin microsoft packages.microsoft.com \
    'dotnet-* aspnetcore-* netstandard-* msodbcsql18 mssql-tools18'
}

ensure_repo() {  # ensure_repo <sury|adoptium|nodesource|microsoft>
  case "$1" in
    sury|adoptium|nodesource|microsoft) "repo_$1" ;;
    *) die "unknown repository '$1'" ;;
  esac
}
