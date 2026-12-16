DESC="Composer (signature verified) + global PHPStan, Psalm, PHP-CS-Fixer, Rector, Laravel installer"
DEPS="base php"
mod_install() {
  local php tmp expected actual b
  php="$(php_bin "$(state_get php-default)")"
  [[ -n "$php" ]] || php="$(php_bin "$DEFAULT_PHP")"
  [[ -n "$php" ]] || php="$(php_bin 8.4)"
  [[ -n "$php" ]] || php="$(php_bin 8.5)"
  [[ -n "$php" ]] || die "No PHP >= 8.2 available for Composer tooling"

  if [[ ! -x /usr/local/bin/composer ]]; then
    log "Composer (installer signature verified)"
    tmp="$(mktemp -d)"
    expected="$(curl -fsSL https://composer.github.io/installer.sig)"
    curl -fsSL https://getcomposer.org/installer -o "$tmp/composer-setup.php"
    actual="$("$php" -r "echo hash_file('sha384', '$tmp/composer-setup.php');")"
    if [[ "$expected" != "$actual" ]]; then
      rm -rf "$tmp"; die "Composer installer checksum mismatch — aborting Composer install"
    fi
    "${SUDO[@]}" "$php" "$tmp/composer-setup.php" --quiet --install-dir=/usr/local/bin --filename=composer
    rm -rf "$tmp"
  else
    "${SUDO[@]}" "$php" /usr/local/bin/composer self-update --quiet || warn "composer self-update failed"
  fi

  # Global tools live in a system COMPOSER_HOME so the shared distrobox $HOME stays clean.
  # One require per package, so a dependency conflict in one tool doesn't block the others.
  log "PHPStan + Psalm + PHP-CS-Fixer + Rector + Laravel installer"
  local pkg
  for pkg in phpstan/phpstan vimeo/psalm friendsofphp/php-cs-fixer rector/rector laravel/installer; do
    "${SUDO[@]}" env COMPOSER_HOME=/usr/local/share/composer COMPOSER_ALLOW_SUPERUSER=1 \
      "$php" /usr/local/bin/composer global require --no-interaction --quiet "$pkg" \
      || record_missing "Composer -> global require $pkg"
  done
  for b in phpstan psalm php-cs-fixer rector laravel; do
    [[ -e "/usr/local/share/composer/vendor/bin/$b" ]] || continue
    "${SUDO[@]}" ln -sf "/usr/local/share/composer/vendor/bin/$b" "/usr/local/bin/$b"
  done
}
