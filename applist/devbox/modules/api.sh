DESC="API / HTTP testing: hurl, oha, websocat (GitHub releases), mkcert (local HTTPS)"
DEPS="base"
# devbox api           install if missing
# devbox api update    fetch newer releases (or the tags pinned in GH_PINS)
_api_releases() {
  gh_release Orange-OpenSource/hurl '^hurl-[0-9.]+-x86_64-unknown-linux-gnu\.tar\.gz$' hurl hurlfmt || true
  gh_release hatoo/oha              '^oha-linux-amd64$'                                  oha         || true
  gh_release vi/websocat            '^websocat\.x86_64-unknown-linux-musl$'              websocat    || true
}
mod_install() {
  # mkcert's CA lives in the shared $HOME (mkcert -CAROOT); libnss3-tools lets it trust browsers.
  install_group "Local HTTPS" mkcert libnss3-tools
  # hurl's gnu build links libcurl + libxml2 dynamically
  apt_install "$(pick libcurl4t64 libcurl4)" "$(pick libxml2 libxml2-16)" || true
  _api_releases
}
mod_update() { GH_UPDATE=1 _api_releases; }
