DESC="Oracle Instant Client (accepts Oracle licence) + oci8 for every PHP"
DEPS="base db-clients"

# Oracle ships Instant Client as signed RPMs only; verify the signature, then convert with alien.
# Taken from the OL9 repo: the standalone downloads are signed with Oracle's OL8 key, whose
# SHA-1 self-signature Debian's rpm (Sequoia) rejects.
install_instantclient() {
  local repo=https://yum.oracle.com/repo/OracleLinux/OL9/oracle/instantclient23/x86_64
  local tmp f p primary href
  if have_pkg oracle-instantclient-basic; then info "Oracle Instant Client already installed"; return 0; fi
  log "Oracle Instant Client (RPM signature verified, converted with alien)"
  apt_install alien rpm libaio1t64
  tmp="$(mktemp -d)"
  curl -fsSL --proto '=https' https://yum.oracle.com/RPM-GPG-KEY-oracle-ol9 -o "$tmp/oracle.key"
  rpmkeys --dbpath "$tmp/rpmdb" --import "$tmp/oracle.key"
  primary="$(curl -fsSL --proto '=https' "$repo/repodata/repomd.xml" | grep -oE 'repodata/[^"]*primary\.xml\.gz' | head -n 1)"
  curl -fsSL --proto '=https' "$repo/$primary" | gunzip > "$tmp/primary.xml"
  for p in basic devel sqlplus; do
    href="$(grep -oE "href=\"getPackage/oracle-instantclient-$p-[0-9][^\"]*\.x86_64\.rpm\"" "$tmp/primary.xml" \
            | cut -d'"' -f2 | sort -V | tail -n 1)"
    [[ -n "$href" ]] || { err "oracle-instantclient-$p not found in $repo"; rm -rf "$tmp"; return 1; }
    f="$tmp/oracle-instantclient-$p.rpm"
    curl -fsSL --proto '=https' "$repo/$href" -o "$f"
    rpmkeys --dbpath "$tmp/rpmdb" --checksig "$f" | grep -q 'digests signatures OK' \
      || { err "Signature check failed for $f"; rm -rf "$tmp"; return 1; }
  done
  ( cd "$tmp" && "${SUDO[@]}" alien --to-deb oracle-instantclient-*.rpm >/dev/null )
  "${SUDO[@]}" env DEBIAN_FRONTEND=noninteractive dpkg -i "$tmp"/oracle-instantclient*.deb
  # Debian renamed libaio.so.1 (t64 transition); Instant Client still asks for the old name.
  if [[ ! -e /usr/lib/x86_64-linux-gnu/libaio.so.1 && -e /usr/lib/x86_64-linux-gnu/libaio.so.1t64 ]]; then
    "${SUDO[@]}" ln -s libaio.so.1t64 /usr/lib/x86_64-linux-gnu/libaio.so.1
  fi
  local lib; lib="$(oracle_lib)"
  [[ -n "$lib" ]] && write_file /etc/ld.so.conf.d/oracle-instantclient.conf "$lib"
  "${SUDO[@]}" ldconfig
  rm -rf "$tmp"
}

mod_install() {
  install_instantclient
  # Build oci8 for PHP versions that are already installed
  php_sync_client_exts oci8
}
