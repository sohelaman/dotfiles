#!/usr/bin/env bash
# `devbox doctor` — verify what is actually installed and working. Read-only.

ver() {  # ver <label> <cmd...>  — ✔ only if the command actually runs successfully
  local label="$1" out rc; shift
  if ! command -v "$1" >/dev/null 2>&1; then
    printf '  \033[31m✘\033[0m %-12s not found\n' "$label"; return 0
  fi
  out="$("$@" 2>&1)" && rc=0 || rc=$?
  out="$(grep -m1 -v '^[[:space:]]*$' <<< "$out" || true)"
  if (( rc == 0 )); then
    printf '  \033[32m✔\033[0m %-12s %s\n' "$label" "$out"
  else
    printf '  \033[31m✘\033[0m %-12s BROKEN (rc=%s): %s\n' "$label" "$rc" "$out"
    record_missing "$label -> runs but fails: $out"
  fi
}

section() { printf '\n  \033[1m%s\033[0m\n' "$1"; }  # sub-heading inside a report

# Warn when a tool resolves outside the container's system paths (e.g. nvm/sdkman in the shared $HOME)
shadow_check() {
  local t p
  log "PATH shadowing check"
  for t in php node npm java python3 go ruby dotnet composer; do
    p="$(command -v "$t" 2>/dev/null || true)"
    [[ -z "$p" ]] && continue
    case "$p" in
      /usr/bin/*|/usr/sbin/*|/usr/local/bin/*|/usr/lib*/*|/opt/*) ;;
      *) warn "$t resolves to $p (not the container install) — check PATH / shell rc in \$HOME" ;;
    esac
  done
  if [[ -n "${JAVA_HOME_HOST:-}" && "${JAVA_HOME_HOST}" != "${JAVA_HOME:-}" ]]; then
    warn "Inherited JAVA_HOME='$JAVA_HOME_HOST' (from host env) was invalid here; /etc/profile.d overrides it on login"
  fi
}

cmd_doctor() {
  # distrobox forwards host env vars; a host JAVA_HOME breaks mvn/gradle. Derive it from alternatives.
  JAVA_HOME_HOST="${JAVA_HOME:-}"
  if command -v java >/dev/null 2>&1; then
    JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
    export JAVA_HOME="${JAVA_HOME%/jre}"
  fi
  shadow_check
  # From here on, check the container's installs, not tools from the shared $HOME.
  PATH="/usr/local/bin:/usr/bin:/bin:/opt/mssql-tools18/bin:$PATH"

  log "Tool versions"
  section "Shell & CLI"
  ver git git --version;           ver tmux tmux -V;              ver fish fish --version
  ver ripgrep rg --version;        ver bat bat --version;         ver eza bash -c 'set -o pipefail; eza --version | sed -n 2p'
  ver fd fd --version;             ver fzf fzf --version;         ver jq jq --version
  ver httpie http --version;       ver htop htop --version;       ver dig dig -v
  ver glow glow --version;         ver hyperfine hyperfine --version
  ver dust dust --version;         ver duf duf --version
  section "Build"
  ver cmake cmake --version;       ver gcc gcc --version;         ver make make --version
  section "PHP"
  ver php php -v;                  ver composer composer --version --no-ansi
  ver pecl pecl version;           ver phpstan phpstan --version; ver psalm psalm --version
  ver laravel laravel --version;   ver php-cs-fixer php-cs-fixer --version --no-ansi
  ver rector rector --version
  section "Node.js"
  ver node node --version;         ver npm npm --version;         ver npx npx --version
  ver yarn yarn --version;         ver gulp gulp --version;       ver grunt grunt --version
  ver webpack node -p "'webpack ' + require('/usr/local/lib/node_modules/webpack/package.json').version"
  ver parcel parcel --version;     ver sv sv --version
  ver ng node -p "'Angular CLI ' + require('/usr/local/lib/node_modules/@angular/cli/package.json').version"
  section "Python"
  ver python3 python3 --version;   ver pip3 pip3 --version
  ver virtualenv virtualenv --version;                            ver uv uv --version
  ver ruff ruff --version;         ver mypy mypy --version
  section "Java & .NET"
  ver java java -version;          ver mvn mvn -v;                ver gradle bash -c 'set -o pipefail; gradle --version | grep -m1 "^Gradle"'
  ver dotnet bash -c 'set -o pipefail; dotnet --list-sdks | cut -d" " -f1 | paste -sd" "'
  section "Other languages"
  ver go go version;               ver rustc rustc --version;     ver cargo cargo --version
  ver ruby ruby --version;         ver gem gem --version
  ver lua lua -v;                  ver luarocks luarocks --version
  ver swipl swipl --version
  section "Security"
  ver opengrep opengrep --version; ver gitleaks gitleaks version;  ver trivy trivy --version
  section "API / HTTP"
  ver hurl bash -c 'set -o pipefail; hurl --version | head -n1 | cut -d" " -f1-2'
  ver oha oha --version;           ver websocat websocat --version
  ver mkcert mkcert -version
  section "Database clients"
  ver mysql mysql --version;       ver psql psql --version;       ver redis-cli redis-cli --version
  ver usql usql --version;         ver mycli mycli --version;     ver pgcli pgcli --version
  ver litecli litecli --version
  ver sqlcmd sqlcmd '-?'
  ver sqlplus bash -c 'ls /usr/lib/oracle/*/client64/bin/sqlplus'

  log "PHP extension matrix"
  local exts=(pdo_mysql mysqli pdo_pgsql pgsql oci8 sqlsrv pdo_sqlsrv redis opcache intl openswoole xdebug)
  # rows = extensions, columns = PHP versions
  local e i w=6 ew=12; local -a vers mods
  mapfile -t vers < <(php_installed_versions)
  for i in "${!vers[@]}"; do mods[i]="$("$(php_bin "${vers[i]}")" -m 2>/dev/null || true)"; done
  printf "  %-${ew}s" "ext"; printf "%-${w}s" "${vers[@]}"; echo
  for e in "${exts[@]}"; do
    printf "  %-${ew}s" "$e"
    for i in "${!vers[@]}"; do
      # pad manually: multibyte ✔ breaks printf width
      if grep -qiE "^(zend )?${e}\$" <<< "${mods[i]}"; then printf '\033[32m✔\033[0m%*s' $((w-1)) ''; else printf '\033[31m✘\033[0m%*s' $((w-1)) ''; fi
    done
    echo
  done
  disk_report
  print_report
}

# Container disk usage: the 10 biggest directories + a total. Only system dirs are measured
# (in distrobox /home and /tmp are host bind mounts). Host view: podman ps -a --size
disk_report() {
  log "Disk usage (container system files)"
  local size path
  "${SUDO[@]}" du -xh --max-depth=3 /usr /opt /var 2>/dev/null | sort -h | tail -n 10 \
    | while IFS=$'\t' read -r size path; do printf '  %-6s %s\n' "$size" "$path"; done
  printf '  \033[1;34m%-6s %s\033[0m\n' "$("${SUDO[@]}" du -xsh --total /usr /opt /var /etc 2>/dev/null | tail -n 1 | cut -f1)" "TOTAL"
}

print_report() {
  if [[ -s "$MISSING_FILE" ]]; then
    log "Missing or broken"
    sed 's/^/  - /' "$MISSING_FILE"
  fi
  if [[ -s "$FAILED_FILE" ]]; then
    log "Modules that failed"
    sed 's/^/  - /' "$FAILED_FILE"
  fi
  return 0
}
