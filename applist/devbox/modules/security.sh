DESC="Secret + dependency/image scanning: gitleaks, trivy (GitHub releases, sha256-verified)"
DEPS="base"
# devbox security           install if missing
# devbox security update    fetch newer releases (or the tags pinned in GH_PINS)
# Debian's gitleaks (8.16) has stale detection rules, so both come from upstream releases.
_security_tools() {
  gh_release gitleaks/gitleaks   '^gitleaks_[0-9.]+_linux_x64\.tar\.gz$'  gitleaks || true
  gh_release aquasecurity/trivy  '^trivy_[0-9.]+_Linux-64bit\.tar\.gz$'   trivy    || true
}
mod_install() { _security_tools; }
mod_update()  { GH_UPDATE=1 _security_tools; }
