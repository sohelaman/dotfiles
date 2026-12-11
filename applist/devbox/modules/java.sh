DESC="JDKs (JAVA_VERSIONS: Temurin 8, OpenJDK 21/25 ...) + Maven + Gradle"
DEPS="base"

jdk_pkg() {  # jdk_pkg <major> -> package to install
  case "$1" in
    8)  echo temurin-8-jdk ;;
    *)  pick "openjdk-$1-jdk" "temurin-$1-jdk" ;;
  esac
}

install_gradle() {
  local meta ver url sumurl tmp
  log "Gradle (latest, SHA-256 verified)"
  meta="$(curl -fsSL https://services.gradle.org/versions/current)"
  ver="$(jq -r .version <<< "$meta")"
  url="$(jq -r .downloadUrl <<< "$meta")"
  sumurl="$(jq -r .checksumUrl <<< "$meta")"
  if [[ -x "/opt/gradle/gradle-${ver}/bin/gradle" ]]; then
    info "Gradle $ver already installed"
  else
    tmp="$(mktemp -d)"
    curl -fsSL "$url" -o "$tmp/gradle.zip"
    echo "$(curl -fsSL "$sumurl")  $tmp/gradle.zip" | sha256sum -c --quiet -
    "${SUDO[@]}" mkdir -p /opt/gradle
    "${SUDO[@]}" unzip -q -o "$tmp/gradle.zip" -d /opt/gradle
    rm -rf "$tmp"
  fi
  "${SUDO[@]}" ln -sfn "/opt/gradle/gradle-${ver}" /opt/gradle/current
  "${SUDO[@]}" ln -sf /opt/gradle/current/bin/gradle /usr/local/bin/gradle
}

java_apply_default() {  # re-assert the remembered JDK so new ones don't hijack `java`
  local d tool p; d="$(state_get jdk-default)"; d="${d:-$DEFAULT_JDK}"
  for tool in java javac; do
    p="$(update-alternatives --list "$tool" 2>/dev/null | grep -E "temurin-$d|java-$d-" | head -n 1 || true)"
    if [[ -n "$p" ]]; then "${SUDO[@]}" update-alternatives --set "$tool" "$p" >/dev/null
    else warn "No $tool alternative for JDK $d"; fi
  done
}

# devbox java [major...]  — install the given JDKs (default: JAVA_VERSIONS) + Maven + Gradle
mod_install() {
  local v; local -a vers=("$@") pkgs=()
  (( ${#vers[@]} )) || read -r -a vers <<< "$JAVA_VERSIONS"
  ensure_repo adoptium
  apt_refresh
  for v in "${vers[@]}"; do pkgs+=("$(jdk_pkg "$v")"); done
  install_group "Java JDKs (${vers[*]}) & Maven" "${pkgs[@]}" maven
  install_gradle
  java_apply_default
}
mod_add() { (( $# )) || die "usage: devbox java add <major>..."; mod_install "$@"; }
# devbox java default 21
mod_default() {
  state_set jdk-default "${1:?usage: devbox java default <major>}"
  java_apply_default
}
# devbox java gradle — update Gradle to the latest release
mod_gradle() { install_gradle; }
