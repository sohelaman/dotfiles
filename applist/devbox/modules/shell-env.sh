DESC="PATH/JAVA_HOME env (bash+fish), php-use / jdk-use helpers, devbox on PATH"
DEPS="base"
mod_install() {
  log "Shell environment (bash/zsh: /etc/profile.d, fish: /etc/fish/conf.d)"
  install_file "$DEVBOX_DIR/files/devbox.sh"   /etc/profile.d/devbox.sh
  install_file "$DEVBOX_DIR/files/devbox.fish" /etc/fish/conf.d/devbox.fish
  "${SUDO[@]}" sed -i "s/__LOCALE__/$DEFAULT_LOCALE/" /etc/profile.d/devbox.sh /etc/fish/conf.d/devbox.fish

  log "Helpers: php-use, jdk-use, devbox"
  install_file "$DEVBOX_DIR/helpers/php-use" /usr/local/bin/php-use 0755
  install_file "$DEVBOX_DIR/helpers/jdk-use" /usr/local/bin/jdk-use 0755
  "${SUDO[@]}" ln -sf "$DEVBOX_DIR/devbox" /usr/local/bin/devbox
}
