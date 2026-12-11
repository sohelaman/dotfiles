DESC="Bangla fonts (Noto, Lohit)"
DEPS="base"
mod_install() {
  install_group "Bangla fonts" \
    fonts-noto-core fonts-noto-ui-core fonts-lohit-beng-bengali fontconfig
  fc-cache -f >/dev/null 2>&1 || true
}
