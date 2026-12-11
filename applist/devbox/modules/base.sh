DESC="Debian sources (trixie + backports), curl/gnupg/jq, system upgrade"
DEPS=""
mod_install() {
  setup_debian_sources
  apt_refresh force
  apt_install ca-certificates curl gnupg jq unzip debian-archive-keyring apt-utils
}
# devbox base upgrade — refresh lists and full-upgrade everything
mod_upgrade() {
  apt_refresh force
  "${APT[@]}" full-upgrade
}
