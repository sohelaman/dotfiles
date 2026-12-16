DESC="mysql/psql/redis/sqlite clients, mycli/pgcli/litecli, usql, unixODBC (no servers)"
DEPS="base"
mod_install() {
  install_group "Database clients (no servers enabled)" \
    default-mysql-client postgresql-client "$(pick redis-tools valkey-tools)" sqlite3 unixodbc \
    mycli pgcli litecli
  alias_bin valkey-cli redis-cli
  # usql: one client for MySQL/Postgres/SQLite/MSSQL/Oracle (GitHub release, sha256-verified)
  gh_release xo/usql '^usql-[0-9.]+-linux-amd64\.tar\.bz2$' usql || true
}
mod_update() { GH_UPDATE=1 gh_release xo/usql '^usql-[0-9.]+-linux-amd64\.tar\.bz2$' usql || true; }
