DESC="System locale (DEFAULT_LOCALE)"
DEPS="base"
mod_install() {
  install_group "Locale ($DEFAULT_LOCALE)" locales
  "${SUDO[@]}" sed -i -E "s/^# *(${DEFAULT_LOCALE//./\\.} .*)/\\1/" /etc/locale.gen
  grep -qE "^${DEFAULT_LOCALE//./\\.} " /etc/locale.gen \
    || write_file /etc/locale.gen "$DEFAULT_LOCALE UTF-8"
  "${SUDO[@]}" locale-gen
  "${SUDO[@]}" update-locale LANG="$DEFAULT_LOCALE"
}
