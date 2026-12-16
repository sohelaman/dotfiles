# Managed by devbox
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1
export NG_CLI_ANALYTICS=false
export LANG=__LOCALE__
for _d in /opt/mssql-tools18/bin /usr/lib/oracle/*/client64/bin "$HOME/go/bin" "$HOME/.dotnet/tools" "$HOME/.local/bin"; do
  if [ -d "$_d" ]; then
    case ":$PATH:" in *":$_d:"*) ;; *) PATH="$PATH:$_d" ;; esac
  fi
done
unset _d
export PATH
if command -v java >/dev/null 2>&1; then
  JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")"
  export JAVA_HOME="${JAVA_HOME%/jre}"
fi
