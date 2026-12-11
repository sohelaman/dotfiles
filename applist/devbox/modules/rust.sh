DESC="rustc, cargo, rustfmt, clippy (Debian packages)"
DEPS="base"
mod_install() {
  install_group "Rust" rustc cargo rustfmt rust-clippy
  command -v cargo >/dev/null 2>&1 || record_missing "Rust -> cargo (not found)"
}
