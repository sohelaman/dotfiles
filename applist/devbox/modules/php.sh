DESC="PHP versions from Sury (PHP_VERSIONS) + extensions + xdebug + PEAR/PECL; sqlsrv/oci8 if clients exist"
DEPS="base"

php_install_version() {
  local v="$1" e; local -a pkgs=()
  log "PHP $v"
  if ! pkg_available "php$v-cli"; then
    warn "No packages for PHP $v in the Sury repository — skipped"
    record_missing "PHP -> php$v (not in repository)"
    return 0
  fi
  for e in $PHP_EXTENSIONS; do pkgs+=("php$v-$e"); done
  [[ "$INSTALL_XDEBUG" == "yes" ]] && pkgs+=("php$v-xdebug")
  # Not every extension is a separate package for every version (json/opcache are built in
  # on newer ones); apt_install only takes the ones that exist.
  apt_install "${pkgs[@]}" || warn "PHP $v install reported errors"
  [[ -n "$(php_bin "$v")" ]] || { record_missing "PHP -> php$v (binary not found)"; return 0; }
  # DB-client extensions are only built when their client library is installed.
  php_sync_client_exts all "$v"
}

# devbox php [ver...]  — install the given versions (default: PHP_VERSIONS)
mod_install() {
  local v; local -a vers=()
  ensure_repo sury
  if (( $# )); then for v in "$@"; do vers+=("$(norm_php "$v")"); done
  else mapfile -t vers < <(php_wanted_versions); fi
  for v in "${vers[@]}"; do php_install_version "$v"; done
  # pear/pecl CLIs; `pecl install` builds against the default php (switch first with php-use)
  install_group "PEAR / PECL" php-pear
  php_apply_default
}
# devbox php add 8.6 [8.5 ...]
mod_add() { (( $# )) || die "usage: devbox php add <ver>..."; mod_install "$@"; }

# devbox php ext <ver|all> <ext>...  — add extensions (apt package, else PECL build)
mod_ext() {
  local target="${1:-}" v e; local -a vers=()
  [[ -n "$target" && $# -ge 2 ]] || die "usage: devbox php ext <ver|all> <ext>..."
  shift
  ensure_repo sury
  if [[ "$target" == all ]]; then mapfile -t vers < <(php_installed_versions); else vers=("$(norm_php "$target")"); fi
  for v in "${vers[@]}"; do
    for e in "$@"; do
      php_ensure_ext "$v" "$e" || record_missing "PHP $v -> $e"
    done
  done
}
# devbox php default 8.2
mod_default() {
  local v; v="$(norm_php "${1:?usage: devbox php default <ver>}")"
  [[ -x "/usr/bin/php$v" ]] || die "PHP $v is not installed"
  state_set php-default "$v"
  php_apply_default
}
# devbox php list
mod_list() {
  local d v; d="$(state_get php-default)"; d="${d:-$DEFAULT_PHP}"
  for v in $(php_installed_versions); do
    printf '  %s%s\n' "$v" "$([[ "$v" == "$d" ]] && echo '  (default)')"
  done
}
# devbox php sync [ver...] — (re)build sqlsrv/oci8 for installed versions
mod_sync() { php_sync_client_exts all "$@"; }
