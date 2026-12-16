#!/usr/bin/env bash
# Tools shipped as GitHub release assets (not packaged for trixie, or Debian's build is too old).
#
# Integrity: each download is checked against the sha256 GitHub recorded for the asset (the
# release API's "digest" field). An asset without a digest is refused. This catches corrupt or
# altered downloads; it does not protect against a compromised upstream release — pin a known
# good tag with GH_PINS in devbox.conf when that matters.

# gh_pin <bin> -> pinned tag from GH_PINS ("trivy=v0.77.0 hurl=8.1.0"), or "latest"
gh_pin() {
  local kv
  for kv in ${GH_PINS:-}; do [[ "${kv%%=*}" == "$1" ]] && { echo "${kv#*=}"; return 0; }; done
  echo latest
}

# gh_release <owner/repo> <asset-regex> <bin> [more bins in the same archive...]
#   Installs the bins into /usr/local/bin. Without GH_UPDATE=1 it does nothing (no network) when
#   every bin is already there; with GH_UPDATE=1 it re-fetches only if the release tag changed.
gh_release() {
  local repo="$1" re="$2"; shift 2
  local -a bins=("$@")
  local key="gh-${bins[0]}" pin api json tag line name url digest tmp f b have=1
  for b in "${bins[@]}"; do [[ -x "/usr/local/bin/$b" ]] || have=0; done
  if (( have )) && [[ "${GH_UPDATE:-}" != 1 ]]; then
    info "${bins[0]} already installed (devbox upgrade to refresh)"; return 0
  fi
  [[ "$(uname -m)" == x86_64 ]] || { record_missing "${bins[0]} -> only x86_64 release assets are configured"; return 1; }

  pin="$(gh_pin "${bins[0]}")"
  if [[ "$pin" == latest ]]; then api="https://api.github.com/repos/$repo/releases/latest"
  else api="https://api.github.com/repos/$repo/releases/tags/$pin"; fi
  if ! json="$(curl -fsSL --proto '=https' --tlsv1.2 -H 'Accept: application/vnd.github+json' "$api")"; then
    record_missing "${bins[0]} -> GitHub API request failed ($api; rate limited?)"; return 1
  fi
  tag="$(jq -r '.tag_name' <<< "$json")"
  if (( have )) && [[ "$(state_get "$key")" == "$tag" ]]; then info "${bins[0]} $tag is current"; return 0; fi

  line="$(jq -r --arg re "$re" \
    '[.assets[] | select(.name | test($re))][0] // empty | "\(.name)\t\(.browser_download_url)\t\(.digest // "")"' <<< "$json")"
  [[ -n "$line" ]] || { record_missing "${bins[0]} -> no asset matching /$re/ in $repo $tag"; return 1; }
  IFS=$'\t' read -r name url digest <<< "$line"
  [[ "$digest" == sha256:* ]] || { record_missing "${bins[0]} -> $name has no sha256 digest on GitHub; refusing"; return 1; }

  log "${bins[0]} $tag ($repo)"
  case "$name" in *.tar.bz2) apt_install bzip2 ;; *.tar.xz) apt_install xz-utils ;; esac
  tmp="$(mktemp -d)"
  if ! curl -fsSL --proto '=https' --tlsv1.2 "$url" -o "$tmp/$name"; then
    rm -rf "$tmp"; record_missing "${bins[0]} -> download failed ($url)"; return 1
  fi
  if ! echo "${digest#sha256:}  $tmp/$name" | sha256sum -c --quiet - >/dev/null 2>&1; then
    rm -rf "$tmp"; record_missing "${bins[0]} -> sha256 mismatch for $name — not installed"; return 1
  fi

  mkdir "$tmp/x"
  case "$name" in
    *.tar.gz|*.tgz) tar -xzf "$tmp/$name" -C "$tmp/x" ;;
    *.tar.bz2)      tar -xjf "$tmp/$name" -C "$tmp/x" ;;
    *.tar.xz)       tar -xJf "$tmp/$name" -C "$tmp/x" ;;
    *.zip)          unzip -q "$tmp/$name" -d "$tmp/x" ;;
    *)              mv "$tmp/$name" "$tmp/x/${bins[0]}" ;;   # bare binary
  esac
  for b in "${bins[@]}"; do
    f="$(find "$tmp/x" -type f -name "$b" | head -n 1)"
    if [[ -z "$f" ]]; then record_missing "${bins[0]} -> '$b' not found inside $name"; continue; fi
    install_file "$f" "/usr/local/bin/$b" 0755
  done
  rm -rf "$tmp"
  state_set "$key" "$tag"
}
