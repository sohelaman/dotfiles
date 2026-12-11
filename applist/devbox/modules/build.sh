DESC="build-essential, cmake, autoconf, gdb, common -dev libs"
DEPS="base"
mod_install() {
  install_group "Development & build tools" \
    build-essential cmake autoconf automake libtool pkgconf ninja-build gdb \
    libssl-dev zlib1g-dev libffi-dev libreadline-dev
}
