DESC="Editors, shells, archivers (vim tmux fish git unrar 7zip ...)"
DEPS="base"
mod_install() {
  local rar=unar
  [[ "$ENABLE_NONFREE" == "yes" ]] && rar=unrar
  install_group "Common tools" \
    vim tmux fish wget git git-lfs "$rar" 7zip zip unzip tar gzip bzip2 xz-utils zstd
}
