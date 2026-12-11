DESC="mysql/psql/redis/sqlite clients + unixODBC (no servers)"
DEPS="base"
mod_install() {
  install_group "Database clients (no servers enabled)" \
    default-mysql-client postgresql-client "$(pick redis-tools valkey-tools)" sqlite3 unixodbc
  alias_bin valkey-cli redis-cli
}
