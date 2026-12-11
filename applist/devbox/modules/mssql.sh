DESC="MS ODBC Driver 18 + sqlcmd (accepts Microsoft EULA) + sqlsrv for every PHP"
DEPS="base db-clients"
mod_install() {
  ensure_repo microsoft
  install_group "Microsoft ODBC Driver 18 + sqlcmd — ACCEPT_EULA=Y" \
    msodbcsql18 mssql-tools18 unixodbc-dev
  # Build sqlsrv/pdo_sqlsrv for PHP versions that are already installed
  php_sync_client_exts sqlsrv
}
