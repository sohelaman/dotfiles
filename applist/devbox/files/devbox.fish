# Managed by devbox
set -gx DOTNET_CLI_TELEMETRY_OPTOUT 1
set -gx DOTNET_NOLOGO 1
set -gx NG_CLI_ANALYTICS false
set -gx LANG __LOCALE__
for d in /opt/mssql-tools18/bin /usr/lib/oracle/*/client64/bin $HOME/go/bin $HOME/.dotnet/tools $HOME/.local/bin
    test -d $d; and fish_add_path -aP $d
end
if type -q java
    set -l jh (path dirname (path dirname (path resolve (command -s java))))
    set -gx JAVA_HOME (string replace -r '/jre$' '' $jh)
end
