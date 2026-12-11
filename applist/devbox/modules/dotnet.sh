DESC=".NET SDKs (DOTNET_SDKS, default 10.0 + 8.0); NuGet is built in"
DEPS="base"
# devbox dotnet [ver...]  e.g. devbox dotnet 9.0
mod_install() {
  local v; local -a vers=("$@") pkgs=()
  (( ${#vers[@]} )) || read -r -a vers <<< "$DOTNET_SDKS"
  ensure_repo microsoft
  for v in "${vers[@]}"; do pkgs+=("dotnet-sdk-$v"); done
  install_group ".NET SDK ${vers[*]}" "${pkgs[@]}"
}
