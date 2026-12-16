# devbox — modular, incremental setup for the Debian 13 distrobox

```
# create the container
distrobox create --name devbox \
  --image docker.io/library/debian:trixie

# enter inside container
distrobox enter devbox

# run installer
~/.dotfiles/applist/devbox/devbox install all

# check status
devbox doctor
```

After `shell-env` runs, `devbox` is on PATH inside the container.

## Day-to-day (incremental)

| Want | Command |
|---|---|
| PHP 8.6 | `devbox php add 8.6` |
| An extension on one/all PHPs | `devbox php ext 8.4 gmp` / `devbox php ext all gmp` |
| PECL extension (default PHP) | `pecl install <ext>` — prefer `devbox php ext` (per-version, apt first) |
| Change default PHP | `devbox php default 8.2` (or `php-use 8.2`) |
| MSSQL / Oracle support | `devbox mssql` / `devbox oracle` (builds the PHP ext for every installed PHP) |
| Another JDK | `devbox java add 17`, `devbox java default 21` |
| Node major | `devbox node 26`, `devbox node npm <pkg>` |
| New Svelte / Angular app | `sv create <name>` / `ng new <name>` (both in `NPM_GLOBALS`) |
| Opengrep SAST (install / refresh) | `devbox opengrep` / `devbox opengrep update` |
| Secret + vuln scanning (gitleaks, trivy) | `devbox security` / `devbox security update` |
| API testing (hurl, oha, websocat, mkcert) | `devbox api` / `devbox api update` |
| .NET SDK | `devbox dotnet 9.0` |
| Any apt package, remembered | `devbox extras add <pkg>` (stored in `extras.list`) |
| Just one tool group | `devbox rust`, `devbox python`, ... |
| Updates | `devbox upgrade` |
| What's here / healthy / disk used | `devbox status` / `devbox doctor` / `devbox disk` |

Every command is idempotent and only does the work that is missing: already-installed packages
trigger no apt call, `apt update` runs only when a repo changed or lists are >1 day old, and
repositories are added by the module that needs them. Dependencies (`base`, `php` for
`composer`, ...) run automatically the first time.

## Layout

```
devbox            entry point / CLI
devbox.conf       your settings (env vars override)
extras.list       extra apt packages
modules/*.sh      one file per feature: DESC, DEPS, mod_install(), optional verbs mod_<verb>()
lib/core.sh       config, apt helpers, state     lib/repos.sh   apt repos (sury, adoptium, ...)
lib/php.sh        PHP/PECL helpers                lib/doctor.sh  verification report
lib/github.sh     gh_release: GitHub release binaries, sha256-verified against GitHub's asset digest
files/ helpers/   profile.d/fish snippets; php-use, jdk-use
```

State lives in `/var/lib/devbox` (module markers, remembered default PHP/JDK so adding a
version never silently changes `php`/`java`). Logs: `/tmp/devbox-<timestamp>.log`.

### Add a module
Create `modules/foo.sh`:
```bash
DESC="what it installs"
DEPS="base"
mod_install() { install_group "Foo" foo foo-extras; }
mod_extra() { ...; }      # → devbox foo extra
```
Then `devbox foo`; add it to `DEFAULT_MODULES` in `devbox.conf` if `install all` should run it.

## Notes
- Existing container: run `devbox install all` once; it's a fast no-op for what's present and
  records the markers. (Oracle/MSSQL licences are accepted by those modules — drop them from
  `DEFAULT_MODULES` if unwanted.)
- Switching Node to an older major than installed needs `sudo apt-get install --allow-downgrades nodejs=...`.
- Angular CLI telemetry is off (`NG_CLI_ANALYTICS=false` in the profile scripts), like .NET's.
- `devbox repos` re-downloads signing keys if a repo starts failing with signature errors.
- GitHub-release tools (gitleaks, trivy, hurl, oha, websocat, usql, glow) are checked against the
  sha256 GitHub records for each asset; that doesn't cover a compromised upstream release, so pin
  tags with `GH_PINS` in `devbox.conf` when you need a reviewed version. The API allows 60
  unauthenticated calls/hour — only `update`/`upgrade` and first installs use it.
- `mkcert -install` puts its CA (including `rootCA-key.pem`) in the shared `$HOME`
  (`mkcert -CAROOT`). Anyone holding that key can mint certificates your browsers trust: keep it
  private and use it only for local development.
- gitleaks/trivy are most useful as a pre-commit hook and in CI; trivy keeps its vulnerability DB in
  `~/.cache/trivy`.
