#!/usr/bin/env bash
# setup-openspec.sh
#
# Installs and configures OpenSpec and GitHub Copilot CLI in a devcontainer
# on a restricted network that allows only an internal npm registry.
#
# Usage:  bash .devcontainer/setup-openspec.sh [event-name]
#   event-name  The devcontainer event that called the script (default: manual).
#               The log is written to ~/devcontainer-<event-name>.log
#
# - Safe to run again: steps that are already done are skipped.
# - Runs as the container user, not root.
# - NPM_TOKEN is read from the environment only. It is never written to disk
#   or to the log (~/.npmrc holds the literal text ${NPM_TOKEN}).
# - Prints an ASCII tree of what is installed, then warnings and errors.
#   Exit code 1 if there were errors.

set -uo pipefail

EVENT="${1:-manual}"
SCRIPT_PATH="$(readlink -f "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(dirname "$SCRIPT_PATH")"
WORKSPACE="${WORKSPACE_DIR:-$(dirname "$SCRIPT_DIR")}"
LOG="$HOME/devcontainer-${EVENT}.log"
START_TS=$(date +%s)

# ---------------------------------------------------------------- settings --
# Defaults come from openspec-setup.env (no secrets in that file).
# Variables already set in the environment (devcontainer remoteEnv) win.
CONFIG="$SCRIPT_DIR/openspec-setup.env"
# shellcheck source=/dev/null
[[ -f "$CONFIG" ]] && source "$CONFIG"

NPM_REGISTRY_URL="${NPM_REGISTRY_URL:-}"
CORP_CA_PEM="${CORP_CA_PEM:-}"
HTTP_PROXY_URL="${HTTP_PROXY_URL:-}"
OPENSPEC_VERSION="${OPENSPEC_VERSION:-}"
OPENSPEC_TOOLS="${OPENSPEC_TOOLS:-github-copilot}"
OPENSPEC_SCOPE="${OPENSPEC_SCOPE:-project}"   # project = skills in <repo>/.agents/skills (committed)
INSTALL_COPILOT="${INSTALL_COPILOT:-1}"
COPILOT_VERSION="${COPILOT_VERSION:-}"
NPM_PREFIX="${NPM_PREFIX:-$HOME/.npm-global}"
ALLOW_ROOT="${ALLOW_ROOT:-0}"
# Unpinned packages: newest stable version published at least this many days ago
# (new releases are quarantined in the registry)
MIN_AGE_DAYS="${MIN_AGE_DAYS:-14}"
# Where CA auto-detection looks (bundles first, then single corporate certs)
CA_SEARCH_PATHS="${CA_SEARCH_PATHS:-/etc/ssl/certs/ca-certificates.crt /etc/pki/tls/certs/ca-bundle.crt /etc/ssl/ca-bundle.pem /etc/ssl/cert.pem /usr/local/share/ca-certificates /etc/pki/ca-trust/source/anchors}"
STATE_DIR="$HOME/.config/openspec-setup"
CA_CACHE="$STATE_DIR/ca-path"

# Registry URL must end with "/" for the auth line to match.
[[ -n "$NPM_REGISTRY_URL" && "$NPM_REGISTRY_URL" != */ ]] && NPM_REGISTRY_URL="$NPM_REGISTRY_URL/"

# ----------------------------------------------------------------- logging --
# Log readable only by the user. All output passes a filter that masks
# credentials in URLs (scheme://user:pass@host -> scheme://***@host).
( umask 077; : > "$LOG" ); chmod 600 "$LOG" 2>/dev/null || true
REDACT='s#(://)[^/@[:space:]]+@#\1***@#g'
if sed -u -E "$REDACT" </dev/null >/dev/null 2>&1; then
  exec > >(sed -u -E "$REDACT" | tee "$LOG") 2>&1
else
  exec > >(sed -E "$REDACT" | tee "$LOG") 2>&1
fi
export NO_COLOR=1 FORCE_COLOR=0   # no ANSI color codes in the log

# Paths written into ~/.bashrc and ~/.npmrc: only these characters are allowed
safe_path() { local re='^[A-Za-z0-9/._+-]+$'; [[ "$1" =~ $re ]]; }

ERRORS=()
REGISTRY_DOWN=0
WARNINGS=()
LAST_OUT=""

log()  { printf '[%s] %s\n' "$(date +%H:%M:%S)" "$*"; }
warn() { WARNINGS+=("$*"); log "WARN:  $*"; }
err()  { ERRORS+=("$*");   log "ERROR: $*"; }

npm_hint() {
  case "$1" in
    *E404*)                       echo " -> package not in the internal registry; ask the platform team to mirror it" ;;
    *E401*|*E403*)                echo " -> registry auth failed; check NPM_TOKEN on your local machine" ;;
    *ETIMEDOUT*|*ENOTFOUND*|*ECONNREFUSED*|*EAI_AGAIN*|*ECONNRESET*)
                                  echo " -> registry not reachable; check NPM_REGISTRY_URL and HTTP_PROXY_URL" ;;
    *SELF_SIGNED_CERT*|*UNABLE_TO_GET_ISSUER_CERT*|*UNABLE_TO_VERIFY_LEAF*|*CERT_*)
                                  rm -f "$CA_CACHE"   # re-detect the CA on the next run
                                  echo " -> TLS not trusted; CA will be re-detected next run, or set CORP_CA_PEM to the company root CA" ;;
    *EBADENGINE*|*"Unsupported engine"*)
                                  echo " -> Node.js too old for this package; use a newer internal Node image" ;;
    *EACCES*|*EPERM*)             echo " -> permission denied; NPM_PREFIX must be inside \$HOME" ;;
  esac
}

# run "description" command args...   -> logs output, records an error on failure
run() {
  local desc="$1"; shift
  local rc=0
  log "$desc"
  LAST_OUT="$("$@" 2>&1)" || rc=$?
  [[ -n "$LAST_OUT" ]] && printf '%s\n' "$LAST_OUT" | sed 's/^/    | /'
  if (( rc != 0 )); then
    err "$desc failed (exit $rc)$(npm_hint "$LAST_OUT")"
  fi
  return "$rc"
}

# Replace a marked block in a file (creates the file if needed).
write_block() {
  local file="$1" content="$2" tmp
  tmp="$(mktemp)"
  if [[ -f "$file" ]]; then
    sed '/^# >>> openspec-setup >>>$/,/^# <<< openspec-setup <<<$/d' "$file" > "$tmp"
  fi
  printf '# >>> openspec-setup >>>\n%s\n# <<< openspec-setup <<<\n' "$content" >> "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

pkg_version() {
  local f="$NPM_PREFIX/lib/node_modules/$1/package.json"
  [[ -f "$f" ]] && sed -n 's/^  "version": *"\([^"]*\)".*/\1/p' "$f" | head -n1
}

# Status values shown in the tree
NODE_V=""; NPM_V=""
ST_NPMRC="not written"; ST_BASHRC="not written"
ST_OPENSPEC="not installed"; ST_COPILOT="skipped (INSTALL_COPILOT=0)"
ST_INIT="not checked"; ST_VALIDATE="not run"; ST_CA="not checked"
OPENSPEC_CHANGED=0

# ------------------------------------------------------------------- steps --
step_preflight() {
  log "OpenSpec setup started (event: $EVENT, user: $(id -un), workspace: $WORKSPACE)"
  chmod u+x "$SCRIPT_PATH" 2>/dev/null || true

  if [[ $EUID -eq 0 && "$ALLOW_ROOT" != "1" ]]; then
    err "running as root; run as the container user (set \"remoteUser\" in devcontainer.json)"
    return 1
  fi
  if ! command -v node >/dev/null || ! command -v npm >/dev/null; then
    err "node/npm not found; use an internal base image that has Node.js 22+"
    return 1
  fi
  NODE_V="$(node -v)"; NPM_V="$(npm -v)"
  if [[ ! -d "$WORKSPACE" || ! -w "$WORKSPACE" ]]; then
    err "workspace $WORKSPACE is missing or not writable by $(id -un)"
    return 1
  fi
  if [[ -z "$NPM_REGISTRY_URL" ]]; then
    err "NPM_REGISTRY_URL is not set (edit .devcontainer/openspec-setup.env)"
    return 1
  fi
  if [[ -n "${NPM_TOKEN:-}" && "$NPM_REGISTRY_URL" != https://* ]]; then
    err "NPM_TOKEN is set but NPM_REGISTRY_URL is not https://; refusing to send the token unencrypted"
    return 1
  fi
  if ! safe_path "$NPM_PREFIX"; then
    err "NPM_PREFIX='$NPM_PREFIX' has unsafe characters (allowed: letters, digits, / . _ + -)"
    return 1
  fi
  local cred_re='://[^/@[:space:]]+@'
  [[ "$NPM_REGISTRY_URL" =~ $cred_re ]] \
    && warn "NPM_REGISTRY_URL contains credentials; use NPM_TOKEN instead"
  if [[ -f "$CONFIG" ]] && grep -Ev '^[[:space:]]*#' "$CONFIG" | grep -Eq "$cred_re"; then
    warn "openspec-setup.env contains a URL with credentials; it is committed to git. Pass HTTP_PROXY_URL through devcontainer.json remoteEnv from your local machine instead"
  fi
  return 0
}

# ---- CA detection ----------------------------------------------------------
# Node.js (npm, OpenSpec, Copilot CLI) does NOT use the system trust store, so
# a corporate CA that curl trusts can still fail in npm. This finds a CA file
# that makes Node trust the registry and passes it via NODE_EXTRA_CA_CERTS.

# tls_probe <ca-file-or-empty>  -> prints ok | tls | net
# Isolated from ~/.npmrc. 401/403/404 count as ok: the TLS handshake worked.
tls_probe() {
  local ca="$1" out rc=0
  local -a e=(npm_config_userconfig=/dev/null npm_config_registry="$NPM_REGISTRY_URL"
              npm_config_fetch_retries=0 npm_config_fetch_timeout=20000 npm_config_update_notifier=false)
  [[ -n "$HTTP_PROXY_URL" ]] && e+=(npm_config_proxy="$HTTP_PROXY_URL" npm_config_https_proxy="$HTTP_PROXY_URL")
  [[ -n "$ca" ]] && e+=(NODE_EXTRA_CA_CERTS="$ca" npm_config_cafile="$ca")
  out="$(env -u NODE_EXTRA_CA_CERTS -u npm_config_cafile "${e[@]}" \
         timeout 60 npm view @fission-ai/openspec version 2>&1)" || rc=$?
  if (( rc == 0 )); then echo ok; return; fi
  case "$out" in
    *E401*|*E403*|*E404*) echo ok ;;
    *SELF_SIGNED_CERT*|*UNABLE_TO_GET_ISSUER_CERT*|*UNABLE_TO_VERIFY_LEAF*|*CERT_*|*certificate*) echo tls ;;
    *) echo net ;;
  esac
}

# to_pem <file>  -> prints the path of a PEM file with a safe name.
# A PEM file with a safe path is used in place. DER files are converted, and
# files with unsafe names are copied, into $STATE_DIR.
to_pem() {
  local f="$1" out name pem=0
  grep -q 'BEGIN CERTIFICATE' "$f" 2>/dev/null && pem=1
  if (( pem )) && safe_path "$f"; then echo "$f"; return 0; fi
  name="$(printf '%s' "$(basename "$f")" | tr -c 'A-Za-z0-9._+-' '_')"
  out="$STATE_DIR/${name%.pem}.pem"
  if (( pem )); then
    cp "$f" "$out" 2>/dev/null || return 1
  else
    command -v openssl >/dev/null || return 1
    openssl x509 -inform der -in "$f" -out "$out" 2>/dev/null || return 1
  fi
  echo "$out"
}

# Name of the CA that issued the registry's chain (for the error message)
ca_issuer_hint() {
  command -v openssl >/dev/null || return 0
  local host port issuer
  host="$(sed -E 's#^https?://([^/:]+).*#\1#' <<<"$NPM_REGISTRY_URL")"
  port="$(sed -nE 's#^https?://[^/:]+:([0-9]+).*#\1#p' <<<"$NPM_REGISTRY_URL")"
  issuer="$(timeout 15 openssl s_client -connect "$host:${port:-443}" -servername "$host" -showcerts \
            </dev/null 2>/dev/null | sed -n 's/^ *i: *//p' | tail -n1)"
  [[ -n "$issuer" ]] && echo " (registry chain issued by: $issuer)"
}

step_ca() {
  mkdir -p "$STATE_DIR" && chmod 700 "$STATE_DIR"
  local p c

  case "$CORP_CA_PEM" in
    none) CORP_CA_PEM=""; ST_CA="off (CORP_CA_PEM=none)"; return 0 ;;
    "")   ;;   # empty = auto-detect, below
    *)
      [[ -r "$CORP_CA_PEM" ]] || { err "CORP_CA_PEM=$CORP_CA_PEM does not exist or is not readable"; return 1; }
      p="$(to_pem "$CORP_CA_PEM")" || { err "CORP_CA_PEM=$CORP_CA_PEM is not a PEM or DER certificate"; return 1; }
      CORP_CA_PEM="$p"; ST_CA="configured"; return 0 ;;
  esac

  if [[ "$NPM_REGISTRY_URL" != https://* ]]; then ST_CA="not needed (http registry)"; return 0; fi

  # Reuse an earlier result: no network calls on normal starts
  if [[ -f "$CA_CACHE" ]]; then
    c="$(cat "$CA_CACHE")"
    if [[ "$c" == "none" ]]; then ST_CA="not needed (cached)"; return 0; fi
    if [[ -r "$c" ]]; then CORP_CA_PEM="$c"; ST_CA="auto-detected (cached)"; return 0; fi
  fi

  log "Detecting which CA Node.js needs to trust $NPM_REGISTRY_URL"
  local first; first="$(tls_probe "")"
  [[ "$first" == net ]] && { sleep 2; first="$(tls_probe "")"; }   # one retry for a network blip
  case "$first" in
    ok)  echo none > "$CA_CACHE"; ST_CA="not needed (Node already trusts the registry)"; return 0 ;;
    net) warn "CA detection skipped: registry not reachable (check NPM_REGISTRY_URL / HTTP_PROXY_URL)"
         ST_CA="unknown (registry unreachable)"; return 0 ;;
  esac

  # Candidates: bundle files first, then every file in the cert folders
  local -a cands=()
  for c in $CA_SEARCH_PATHS; do
    if [[ -f "$c" ]]; then cands+=("$c")
    elif [[ -d "$c" ]]; then while IFS= read -r f; do cands+=("$f"); done < <(find "$c" -type f 2>/dev/null | sort)
    fi
  done
  log "Trying ${#cands[@]} installed CA file(s)"
  for c in "${cands[@]}"; do
    p="$(to_pem "$c")" || continue
    if [[ "$(tls_probe "$p")" == ok ]]; then
      CORP_CA_PEM="$p"; echo "$p" > "$CA_CACHE"; ST_CA="auto-detected"
      log "Node.js trusts the registry with: $p"; return 0
    fi
  done

  ST_CA="NOT FOUND"
  err "none of the ${#cands[@]} installed CA files makes Node.js trust the registry$(ca_issuer_hint). Get the root CA (PEM) from the platform team and set CORP_CA_PEM"
  return 1
}

step_npmrc() {
  # Last check before any path is written into ~/.npmrc or ~/.bashrc
  if [[ -n "$CORP_CA_PEM" ]] && ! safe_path "$CORP_CA_PEM"; then
    err "CA path '$CORP_CA_PEM' has unsafe characters (allowed: letters, digits, / . _ + -)"
    return 1
  fi
  local lines="prefix=$NPM_PREFIX
registry=$NPM_REGISTRY_URL
fetch-retries=2
fetch-retry-maxtimeout=20000
fetch-timeout=60000
fund=false
audit=false
update-notifier=false"
  if [[ -n "${NPM_TOKEN:-}" ]]; then
    # Literal ${NPM_TOKEN}: npm reads the value from the environment at run time.
    # shellcheck disable=SC2016
    lines+=$'\n'"${NPM_REGISTRY_URL#http*:}"':_authToken=${NPM_TOKEN}'
  else
    warn "NPM_TOKEN is not set; using the registry without auth"
  fi
  [[ -n "$CORP_CA_PEM" ]]    && lines+=$'\n'"cafile=$CORP_CA_PEM"
  [[ -n "$HTTP_PROXY_URL" ]] && lines+=$'\n'"proxy=$HTTP_PROXY_URL"$'\n'"https-proxy=$HTTP_PROXY_URL"

  write_block "$HOME/.npmrc" "$lines" && chmod 600 "$HOME/.npmrc" \
    && ST_NPMRC="written" || { err "could not write ~/.npmrc"; return 1; }
  mkdir -p "$NPM_PREFIX/bin" "$NPM_PREFIX/lib"
}

step_shell_env() {
  local lines="export NPM_CONFIG_PREFIX=\"$NPM_PREFIX\"
case \":\$PATH:\" in *\":$NPM_PREFIX/bin:\"*) ;; *) export PATH=\"$NPM_PREFIX/bin:\$PATH\" ;; esac
export OPENSPEC_TELEMETRY=0
export DO_NOT_TRACK=1"
  [[ -n "$CORP_CA_PEM" ]] && lines+=$'\n'"export NODE_EXTRA_CA_CERTS=\"$CORP_CA_PEM\""

  write_block "$HOME/.bashrc" "$lines" && ST_BASHRC="written" \
    || { err "could not write ~/.bashrc"; return 1; }

  # Same settings for the rest of this script
  export NPM_CONFIG_PREFIX="$NPM_PREFIX"
  export PATH="$NPM_PREFIX/bin:$PATH"
  export OPENSPEC_TELEMETRY=0 DO_NOT_TRACK=1
  [[ -n "$CORP_CA_PEM" ]] && export NODE_EXTRA_CA_CERTS="$CORP_CA_PEM"
  return 0
}

# resolve_version <package>
#   Prints the newest stable version (x.y.z, no prereleases) published at least
#   MIN_AGE_DAYS ago. On npm failure prints npm's output and returns 1.
#   Returns 2 if no version is old enough.
resolve_version() {
  local out
  out="$(npm view "$1" time versions --json 2>&1)" || { printf '%s' "$out"; return 1; }
  node -e '
    let d; try { d = JSON.parse(require("fs").readFileSync(0, "utf8")); } catch (e) { process.exit(2); }
    const cutoff = Date.now() - Number(process.argv[1]) * 86400000;
    const time = d.time || {}, vers = Array.isArray(d.versions) ? d.versions : [d.versions];
    const ok = vers.filter((v) => /^\d+\.\d+\.\d+$/.test(v) && time[v] && Date.parse(time[v]) <= cutoff)
      .map((v) => v.split(".").map(Number))
      .sort((a, b) => a[0] - b[0] || a[1] - b[1] || a[2] - b[2]);
    if (!ok.length) process.exit(2);
    console.log(ok[ok.length - 1].join("."));
  ' "$MIN_AGE_DAYS" <<<"$out"
}

# ensure_pkg <package> <wanted-version-or-empty> <status-var-name>
ensure_pkg() {
  local pkg="$1" want="$2" var="$3" have
  have="$(pkg_version "$pkg")"

  # Fast path: pinned version already installed -> no network calls
  if [[ -n "$want" && "$have" == "$want" ]]; then
    printf -v "$var" '%s (already installed)' "$have"; return 0
  fi

  # Registry already failed for an earlier package: do not wait for another timeout
  if (( REGISTRY_DOWN )); then
    if [[ -n "$have" ]]; then
      printf -v "$var" '%s (kept, registry unreachable)' "$have"; return 0
    fi
    err "$pkg: skipped, registry unreachable (see first error)"
    printf -v "$var" 'MISSING'; return 1
  fi

  if [[ -z "$want" ]]; then
    local rrc=0
    want="$(resolve_version "$pkg")" || rrc=$?
    if (( rrc == 2 )); then
      if [[ -n "$have" ]]; then
        warn "$pkg: no version older than $MIN_AGE_DAYS days in the registry, keeping installed $have"
        printf -v "$var" '%s (kept)' "$have"; return 0
      fi
      err "$pkg: no stable version older than $MIN_AGE_DAYS days in the registry; pin a version or lower MIN_AGE_DAYS"
      printf -v "$var" 'MISSING'; return 1
    elif (( rrc != 0 )); then
      [[ "$(npm_hint "$want")" == *"not reachable"* ]] && REGISTRY_DOWN=1
      if [[ -n "$have" ]]; then
        warn "$pkg: registry check failed, keeping installed $have$(npm_hint "$want")"
        printf -v "$var" '%s (kept, registry unreachable)' "$have"; return 0
      fi
      err "$pkg: cannot read versions from registry$(npm_hint "$want")"
      printf -v "$var" 'MISSING'; return 1
    fi
    log "$pkg: not pinned; newest stable version older than $MIN_AGE_DAYS days is $want"
    if [[ "$have" == "$want" ]]; then
      printf -v "$var" '%s (already installed)' "$have"; return 0
    fi
  fi

  if run "Installing $pkg@$want${have:+ (was $have)}" \
       npm install -g --engine-strict --no-audit --no-fund "$pkg@$want"; then
    printf -v "$var" '%s (installed%s)' "$want" "${have:+, was $have}"
    [[ "$pkg" == "@fission-ai/openspec" ]] && OPENSPEC_CHANGED=1
    return 0
  fi
  [[ "$(npm_hint "$LAST_OUT")" == *"not reachable"* ]] && REGISTRY_DOWN=1
  if [[ -n "$have" ]]; then
    printf -v "$var" '%s (upgrade to %s FAILED)' "$have" "$want"
  else
    printf -v "$var" 'FAILED'
  fi
  return 1
}

step_packages() {
  ensure_pkg "@fission-ai/openspec" "$OPENSPEC_VERSION" ST_OPENSPEC
  if [[ "$INSTALL_COPILOT" == "1" ]]; then
    ensure_pkg "@github/copilot" "$COPILOT_VERSION" ST_COPILOT
  fi
}

step_init() {
  if ! command -v openspec >/dev/null; then
    ST_INIT="skipped (openspec not installed)"; return 1
  fi
  local init_args=(--tools "$OPENSPEC_TOOLS" --scope "$OPENSPEC_SCOPE" --no-copilot-cloud --no-animation)
  if [[ ! -d "$WORKSPACE/openspec" ]] || (( $(count_skills) == 0 )); then
    # init is safe to run again; it also restores missing skills
    local what="created"; [[ -d "$WORKSPACE/openspec" ]] && what="present, skills restored"
    run "Initializing OpenSpec (openspec init ${init_args[*]})" \
      bash -c 'cd "$1" && shift && timeout 300 openspec init "$@" </dev/null' _ "$WORKSPACE" "${init_args[@]}" \
      && ST_INIT="$what" || { ST_INIT="init FAILED"; return 1; }
  elif (( OPENSPEC_CHANGED )); then
    run "Regenerating skills for the new version (openspec update)" \
      bash -c 'cd "$1" && timeout 300 openspec update </dev/null' _ "$WORKSPACE" \
      && ST_INIT="present, updated for new version" || ST_INIT="present, update FAILED"
  else
    ST_INIT="present (skipped)"
  fi

  # Spec content problems are warnings, not setup errors
  local out rc=0
  out="$(cd "$WORKSPACE" && timeout 120 openspec validate --all --strict --no-interactive 2>&1 </dev/null)" || rc=$?
  [[ -n "$out" ]] && printf '%s\n' "$out" | sed 's/^/    | /'
  if (( rc == 0 )); then
    ST_VALIDATE="passed"
  else
    ST_VALIDATE="FAILED (see log)"
    warn "openspec validate --all --strict reported problems in specs/changes"
  fi
}

# -------------------------------------------------------------------- tree --
row() {  # row <prefix> <label> <value>   -> values aligned at column 44
  local pad=$(( 44 - ${#1} - ${#2} )); (( pad < 1 )) && pad=1
  printf '%s%s%*s%s\n' "$1" "$2" "$pad" '' "$3"
}

count_dirs() { [[ -d "$1" ]] && find "$1" -mindepth 1 -maxdepth 1 -type d ! -name archive | wc -l | tr -d ' ' || echo 0; }

# Skills folder: project scope -> <repo>/.agents/skills, global scope -> ~/.agents/skills
skills_dir() { [[ "$OPENSPEC_SCOPE" == "global" ]] && echo "$HOME/.agents/skills" || echo "$WORKSPACE/.agents/skills"; }
count_skills() { find "$(skills_dir)" -mindepth 1 -maxdepth 1 -type d -name 'openspec*' 2>/dev/null | wc -l | tr -d ' '; }

print_tree() {
  local dur=$(( $(date +%s) - START_TS ))
  local ws="$WORKSPACE"
  local specs changes skills copilot_cli token
  specs="$(count_dirs "$ws/openspec/specs")"
  changes="$(count_dirs "$ws/openspec/changes")"
  skills="$(count_skills)"
  token="none"; [[ -n "${NPM_TOKEN:-}" ]] && token='from $NPM_TOKEN (not stored)'
  copilot_cli="$ST_COPILOT"

  echo
  echo "OpenSpec devcontainer setup"
  echo "|-- run"
  row "|   |-- "  "event"          "$EVENT"
  row "|   |-- "  "user"           "$(id -un) (uid $(id -u))"
  row "|   |-- "  "log"            "$LOG"
  row "|   \`-- " "duration"       "${dur}s"
  echo "|-- runtime"
  row "|   |-- "  "node"           "${NODE_V:-MISSING}"
  row "|   \`-- " "npm"            "${NPM_V:-MISSING}"
  echo "|-- npm config (~/.npmrc: $ST_NPMRC)"
  row "|   |-- "  "registry"       "${NPM_REGISTRY_URL:-NOT SET}"
  row "|   |-- "  "auth token"     "$token"
  row "|   |-- "  "ca file"        "${CORP_CA_PEM:-none} [$ST_CA]"
  row "|   |-- "  "proxy"          "${HTTP_PROXY_URL:-none}"
  row "|   \`-- " "global prefix"  "$NPM_PREFIX"
  echo "|-- shell env (~/.bashrc: $ST_BASHRC)"
  row "|   |-- "  "PATH"           "+ $NPM_PREFIX/bin"
  row "|   \`-- " "telemetry"      "off (OPENSPEC_TELEMETRY=0, DO_NOT_TRACK=1)"
  echo "|-- global npm packages"
  row "|   |-- "  "@fission-ai/openspec" "$ST_OPENSPEC"
  row "|   \`-- " "@github/copilot"      "$copilot_cli"
  if [[ "$INSTALL_COPILOT" == "1" ]]; then
    row "|       \`-- " "login"           "manual, once: run 'copilot' then /login"
  fi
  echo "\`-- workspace $ws"
  row "    |-- "  "openspec/"      "$ST_INIT"
  row "    |   |-- "  "specs/"     "$specs capabilities"
  row "    |   \`-- " "changes/"   "$changes active"
  row "    |-- "  "skills ($OPENSPEC_SCOPE)" "$skills in $(skills_dir)"
  row "    \`-- " "validate"       "$ST_VALIDATE"
  echo

  if (( ${#WARNINGS[@]} )); then
    echo "Warnings (${#WARNINGS[@]}):"
    printf '  - %s\n' "${WARNINGS[@]}"
    echo
  fi
  if (( ${#ERRORS[@]} )); then
    echo "Errors (${#ERRORS[@]}):"
    local i=1 e
    for e in "${ERRORS[@]}"; do printf '  %d. %s\n' "$i" "$e"; i=$((i+1)); done
    echo
    echo "RESULT: FAILED - ${#ERRORS[@]} error(s). Full log: $LOG"
  else
    echo "RESULT: OK. Open a new terminal (or run: source ~/.bashrc). Full log: $LOG"
  fi
}

# -------------------------------------------------------------------- main --
main() {
  step_preflight || return
  step_ca        || return
  step_npmrc     || return
  step_shell_env || return
  step_packages
  step_init
}

main
print_tree
(( ${#ERRORS[@]} == 0 ))
