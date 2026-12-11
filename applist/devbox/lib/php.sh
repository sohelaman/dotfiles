#!/usr/bin/env bash
# PHP helpers shared by the php, oracle and mssql modules.

php_bin() {  # php_bin <ver> -> path to that PHP binary, or empty
  [[ -x "/usr/bin/php$1" ]] && echo "/usr/bin/php$1"
  return 0
}
php_installed_versions() {
  local f
  for f in /usr/bin/php[0-9].[0-9]; do [[ -x "$f" ]] && echo "${f##*/php}"; done | sort -V
  return 0
}

# pecl release that still supports a given PHP version ("" = not available for it)
sqlsrv_for() {
  case "$1" in
    5.6) echo "" ;;
    7.0) echo "5.3.0" ;;  7.1) echo "5.6.1" ;;  7.2) echo "5.8.1" ;;  7.3) echo "5.9.0" ;;
    7.4) echo "5.10.1" ;; 8.0) echo "5.11.1" ;; 8.1) echo "5.12.0" ;;
    8.2|8.3|8.4|8.5) echo "latest" ;;
    # PECL's newest (5.13.3) doesn't compile against PHP 8.6; 5.14.0 does but is GitHub-only.
    *)   echo "github:v5.14.0" ;;
  esac
}
oci8_for() {
  case "$1" in
    5.6) echo "2.0.12" ;;
    7.*) echo "2.2.0" ;;
    8.0) echo "3.0.1" ;;
    8.1) echo "3.2.1" ;;
    8.2|8.3) echo "3.3.0" ;;
    *)   echo "latest" ;;
  esac
}

# ext_build <php-ver> <ext> <pecl-version|latest> [configure args...]
# Builds a PECL tarball against that version's phpize/php-config in a fresh directory and
# enables it via phpenmod. Avoids the pecl tool: its temp dir and registry are shared by all
# versions, and its "already loaded" check runs against the default php, not the target.
# -I shared/: old sqlsrv config.m4 fails to add it under autoconf 2.72.
# EXT_CPPFLAGS (env) adds include paths, e.g. the Instant Client SDK for oci8 2.x.
ext_build() {
  local v="$1" ext="$2" rel="$3"; shift 3
  local url="https://pecl.php.net/get/$ext" tmp src gh=""
  if [[ "$rel" == github:* ]]; then      # microsoft/msphpsql release tag (sqlsrv, pdo_sqlsrv)
    gh="${rel#github:}"; url="https://api.github.com/repos/microsoft/msphpsql/tarball/$gh"
  elif [[ "$rel" != "latest" ]]; then url+="-$rel"; fi
  if "/usr/bin/php$v" -m 2>/dev/null | grep -qix "$ext"; then info "PHP $v: $ext already enabled"; return 0; fi
  [[ -x "/usr/bin/phpize$v" ]] || { err "phpize$v missing (php$v-dev)"; return 1; }
  log "PHP $v: building $ext ${rel}"
  tmp="$(mktemp -d)"
  curl -fsSL --proto '=https' "$url" | tar -xz -C "$tmp" || { rm -rf "$tmp"; return 1; }
  if [[ -n "$gh" ]]; then
    src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d | head -n 1)/source"
    [[ -d "$src/$ext" && -d "$src/shared" ]] || { rm -rf "$tmp"; return 1; }
    cp -r "$src/shared" "$src/$ext/shared"   # what the repo's packagize.sh does for PECL
    src="$src/$ext"
  else
    src="$(find "$tmp" -mindepth 1 -maxdepth 1 -type d -name "$ext-*" | head -n 1)"
  fi
  [[ -n "$src" ]] || { rm -rf "$tmp"; return 1; }
  ( cd "$src" \
    && "/usr/bin/phpize$v" >/dev/null \
    && CPPFLAGS="${EXT_CPPFLAGS:-}" CFLAGS="$PECL_CFLAGS" CXXFLAGS="-O2 -I$src/shared" ./configure -q --with-php-config="/usr/bin/php-config$v" "$@" \
    && make -s -j"$(nproc)" >/dev/null \
    && "${SUDO[@]}" make -s install ) || { rm -rf "$tmp"; return 1; }
  rm -rf "$tmp"
  write_file "/etc/php/$v/mods-available/$ext.ini" "; priority=30
extension=$ext.so"
  "${SUDO[@]}" phpenmod -v "$v" -s ALL "$ext"
}

oracle_lib() { ls -d /usr/lib/oracle/*/client64/lib 2>/dev/null | sort -V | tail -n 1 || true; }
oracle_inc() { ls -d /usr/include/oracle/*/client64 2>/dev/null | sort -V | tail -n 1 || true; }

# php_ensure_ext <ver> <ext> — apt package if one exists, else build from PECL.
# sqlsrv/pdo_sqlsrv/oci8 need their client libraries (`devbox mssql` / `devbox oracle`) first.
php_ensure_ext() {
  local v="$1" ext="$2" rel lib inc
  [[ -n "$(php_bin "$v")" ]] || { err "PHP $v is not installed"; return 1; }
  case "$ext" in
    sqlsrv|pdo_sqlsrv)
      have_pkg msodbcsql18 || { err "$ext needs the ODBC driver: run 'devbox mssql' first"; return 1; }
      rel="$(sqlsrv_for "$v")"
      [[ -n "$rel" ]] || { warn "PHP $v: no $ext release supports this version"; return 0; }
      apt_install unixodbc-dev
      ext_build "$v" "$ext" "$rel" ;;
    oci8)
      lib="$(oracle_lib)"; inc="$(oracle_inc)"
      [[ -n "$lib" ]] || { err "oci8 needs Instant Client: run 'devbox oracle' first"; return 1; }
      EXT_CPPFLAGS="${inc:+-I$inc}" ext_build "$v" oci8 "$(oci8_for "$v")" --with-oci8="instantclient,$lib" ;;
    *)
      if pkg_available "php$v-$ext"; then
        apt_install "php$v-$ext"
      else
        warn "No php$v-$ext package — trying PECL"
        ext_build "$v" "$ext" latest
      fi ;;
  esac
}

# php_sync_client_exts <sqlsrv|oci8|all> [ver...] — build the DB-client extensions for versions
# whose client library is present. Called after installing a PHP version or a client.
php_sync_client_exts() {
  local what="$1" v e; shift
  local -a vers=("$@")
  (( ${#vers[@]} )) || mapfile -t vers < <(php_installed_versions)
  for v in "${vers[@]}"; do
    [[ -n "$(php_bin "$v")" ]] || continue
    if [[ "$what" != oci8 ]] && have_pkg msodbcsql18; then
      for e in sqlsrv pdo_sqlsrv; do
        php_ensure_ext "$v" "$e" || record_missing "PHP $v -> $e (build failed)"
      done
    fi
    if [[ "$what" != sqlsrv && -n "$(oracle_lib)" ]]; then
      php_ensure_ext "$v" oci8 || record_missing "PHP $v -> oci8 (build failed)"
    fi
  done
}

php_apply_default() {  # re-assert the remembered default so new versions don't hijack `php`
  local d t; d="$(state_get php-default)"; d="${d:-$DEFAULT_PHP}"
  if [[ -x "/usr/bin/php$d" ]]; then
    for t in php phpize php-config; do
      [[ -x "/usr/bin/$t$d" ]] && "${SUDO[@]}" update-alternatives --set "$t" "/usr/bin/$t$d" >/dev/null || true
    done
    info "Default php -> /usr/bin/php$d"
  else
    warn "Default PHP $d not installed; alternatives left on auto"
  fi
}
