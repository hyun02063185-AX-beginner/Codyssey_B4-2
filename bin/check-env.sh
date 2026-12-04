#!/bin/bash
# check-env.sh - B4-2 preflight for the agent-leak-app run conditions (no app is started).
# Deploy path: /opt/agent-app/bin/check-env.sh (root:root 0755)
#
# usage: check-env.sh [--env-file FILE] [--set KEY=VALUE]... [--as USER] [--paths-only]
#                     [--no-port-check] [--emit]
#   --env-file FILE   KEY=VALUE file (default /etc/default/agent-app). Parsed, never sourced:
#                     no expansion, no commands; only the keys below are accepted.
#   --set KEY=VALUE   experiment value (MEMORY_LIMIT, CPU_MAX_OCCUPY, MULTI_THREAD_ENABLE). These are given
#                     per run only: the same keys in the env file are an ERROR.
#   --as USER         also check the run user (regular, nologin shell, no extra groups, not sudo) and its
#                     access (needs root; uses setpriv, nothing is executed as USER except `test`).
#                     Without it only owner/mode checks are done.
#   --paths-only      experiment values may be unset (they are not decided yet); still range-checked if set
#   --no-port-check   skip "port already in use" check
#   --emit            on success print the validated KEY=VALUE lines on stdout (report goes to stderr)
# exit: 0 all checks OK (warnings allowed)  1 at least one ERROR  2 usage error
# The key file content is never printed; only its existence, size, line count, owner and mode are checked
# (required: root:<run user's group> 0640). Values echoed in messages are cut to printable characters.
#
# Official run conditions (B4-2 task M1.1):
#   AGENT_HOME=/opt/agent-app  AGENT_PORT=15034  AGENT_UPLOAD_DIR=$AGENT_HOME/upload_files
#   AGENT_KEY_PATH=$AGENT_HOME/api_keys (directory holding secret.key)  AGENT_LOG_DIR=/var/log/agent-app
#   MEMORY_LIMIT integer 50-512   CPU_MAX_OCCUPY integer 10-100   MULTI_THREAD_ENABLE true|false

set -u
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin

ENV_FILE=/etc/default/agent-app; AS_USER=""; PATHS_ONLY=0; PORT_CHECK=1; EMIT=0
PATH_KEYS="AGENT_HOME AGENT_PORT AGENT_UPLOAD_DIR AGENT_KEY_PATH AGENT_LOG_DIR"
EXP_KEYS="MEMORY_LIMIT CPU_MAX_OCCUPY MULTI_THREAD_ENABLE"
OPT_KEYS="AGENT_PROCESS_PATTERN"
declare -A V=() SETS=()
ERRORS=0; WARNS=0

usage() { sed -n '4,19p' "$0" | sed 's/^# \{0,1\}//'; }
cln() { local s=${1//[^[:print:]]/?}; printf '%s' "${s:0:80}"; }   # user-supplied value -> printable, short
out() { if [ "$EMIT" -eq 1 ]; then printf '%s\n' "$*" >&2; else printf '%s\n' "$*"; fi; }
ok()   { out "[OK]    $1 $2"; }
info() { out "[INFO]  $1 $2"; }
warn() { out "[WARN]  $1 $2"; WARNS=$((WARNS+1)); }
err()  { out "[ERROR] $1 $2"; ERRORS=$((ERRORS+1)); }
is_key() { local k; for k in $PATH_KEYS $EXP_KEYS $OPT_KEYS; do [ "$k" = "$1" ] && return 0; done; return 1; }
is_exp() { local k; for k in $EXP_KEYS; do [ "$k" = "$1" ] && return 0; done; return 1; }

while [ $# -gt 0 ]; do
  case $1 in
    --env-file) [ $# -ge 2 ] || { echo "check-env.sh: --env-file needs a value" >&2; exit 2; }; ENV_FILE=$2; shift 2;;
    --set) [ $# -ge 2 ] || { echo "check-env.sh: --set needs KEY=VALUE" >&2; exit 2; }
           [[ $2 == *=* ]] || { echo "check-env.sh: --set needs KEY=VALUE: '$(cln "$2")'" >&2; exit 2; }
           k=${2%%=*}; is_exp "$k" || { echo "check-env.sh: --set only accepts $EXP_KEYS (got '$(cln "$k")')" >&2; exit 2; }
           SETS[$k]=${2#*=}; shift 2;;
    --as) [ $# -ge 2 ] || { echo "check-env.sh: --as needs a user" >&2; exit 2; }; AS_USER=$2; shift 2;;
    --paths-only) PATHS_ONLY=1; shift;;
    --no-port-check) PORT_CHECK=0; shift;;
    --emit) EMIT=1; shift;;
    -h|--help) usage; exit 0;;
    *) echo "check-env.sh: unknown argument: $(cln "$1")" >&2; usage >&2; exit 2;;
  esac
done

# ---------------------------------------------------------------- env file
if [ ! -f "$ENV_FILE" ] || [ ! -r "$ENV_FILE" ]; then
  err CONFIG "env file not readable: $ENV_FILE"
else
  own=$(stat -c '%U:%G %a' -- "$ENV_FILE")
  case ${own##* } in *[2367]?|*?[2367]) err CONFIG "env file is group/other writable ($own): $ENV_FILE";; esac
  [ "${own%%:*}" = root ] || err CONFIG "env file must be owned by root ($own): $ENV_FILE"
  n=0
  while IFS= read -r line || [ -n "$line" ]; do
    n=$((n+1))
    case $line in ''|'#'*) continue;; esac
    if [[ $line =~ ^([A-Z_][A-Z0-9_]*)=(.*)$ ]]; then
      k=${BASH_REMATCH[1]}; v=${BASH_REMATCH[2]}
      if is_exp "$k"; then err CONFIG "$ENV_FILE:$n experiment value $k must not be in the env file (give it per run with --set)"
      elif is_key "$k"; then V[$k]=$v; else warn CONFIG "$ENV_FILE:$n unknown key ignored: $k"; fi
    else
      err CONFIG "$ENV_FILE:$n not a KEY=VALUE line (quotes, export and expansion are not supported)"
    fi
  done <"$ENV_FILE"
  info CONFIG "env file $ENV_FILE ($own)"
fi
for k in "${!SETS[@]}"; do V[$k]=${SETS[$k]}; info CONFIG "set $k=$(cln "${SETS[$k]}")"; done

# ---------------------------------------------------------------- required / fixed values
for k in $PATH_KEYS; do
  [ -n "${V[$k]:-}" ] || err VALUE "required variable missing or empty: $k"
done
fixed() { # key expected
  [ -n "${V[$1]:-}" ] || return
  if [ "${V[$1]}" = "$2" ]; then ok VALUE "$1=$2"; else err VALUE "$1='$(cln "${V[$1]}")' but the official value is '$2'"; fi
}
fixed AGENT_HOME /opt/agent-app
fixed AGENT_PORT 15034
H=${V[AGENT_HOME]:-/opt/agent-app}
fixed AGENT_UPLOAD_DIR "$H/upload_files"
fixed AGENT_KEY_PATH "$H/api_keys"
fixed AGENT_LOG_DIR /var/log/agent-app

range() { # key min max
  local v=${V[$1]:-}
  if [ -z "$v" ]; then
    if [ "$PATHS_ONLY" -eq 1 ]; then info VALUE "$1 not set (experiment value not decided yet)"
    else err VALUE "required experiment variable missing: $1 (set it with --set $1=...)"; fi
    return
  fi
  if ! [[ $v =~ ^[1-9][0-9]{0,5}$ ]]; then err VALUE "$1='$(cln "$v")' is not a plain positive integer ($2-$3)"; return; fi
  if (( v < $2 || v > $3 )); then err VALUE "$1=$v out of range $2-$3"; else ok VALUE "$1=$v (range $2-$3)"; fi
}
range MEMORY_LIMIT 50 512
range CPU_MAX_OCCUPY 10 100
v=${V[MULTI_THREAD_ENABLE]:-}
if [ -z "$v" ]; then
  if [ "$PATHS_ONLY" -eq 1 ]; then info VALUE "MULTI_THREAD_ENABLE not set (experiment value not decided yet)"
  else err VALUE "required experiment variable missing: MULTI_THREAD_ENABLE (set it with --set MULTI_THREAD_ENABLE=...)"; fi
elif [ "$v" = true ] || [ "$v" = false ]; then ok VALUE "MULTI_THREAD_ENABLE=$v"
else err VALUE "MULTI_THREAD_ENABLE='$(cln "$v")' must be exactly true or false"; fi

# ---------------------------------------------------------------- paths (owner / mode)
mode_of() { stat -c '%U:%G %a %F' -- "$1" 2>/dev/null; }
wbits() { # mode -> 0 if group/other cannot write
  local m=$1; m=${m: -2}; case $m in *[2367]*) return 1;; esac; return 0; }
chk_dir() { # label path
  local p=$2 m
  if [ -L "$p" ]; then err PATH "$1 is a symlink: $p"; return; fi
  if [ ! -d "$p" ]; then err PATH "$1 is not a directory: $p"; return; fi
  m=$(mode_of "$p"); ok PATH "$1 $p ($m)"
}
KEY_FILE=""; BIN=""
if [ -n "${V[AGENT_HOME]:-}" ]; then
  chk_dir AGENT_HOME "${V[AGENT_HOME]}"
  m=$(mode_of "${V[AGENT_HOME]}") && { set -- $m; wbits "$2" || err PATH "AGENT_HOME is group/other writable ($m)"; [ "${1%%:*}" = root ] || warn PATH "AGENT_HOME not owned by root ($m)"; }
  BIN=${V[AGENT_HOME]}/agent-leak-app
  if [ -L "$BIN" ] || [ ! -f "$BIN" ]; then err PATH "binary missing or not a regular file: $BIN"
  else
    m=$(mode_of "$BIN"); set -- $m
    wbits "$2" || err PATH "binary is group/other writable ($m): $BIN"
    [ -x "$BIN" ] || [ $(( 8#$2 & 8#111 )) -ne 0 ] || err PATH "binary has no execute bit ($m): $BIN"
    ok PATH "binary $BIN ($m)"
  fi
fi
[ -n "${V[AGENT_UPLOAD_DIR]:-}" ] && chk_dir AGENT_UPLOAD_DIR "${V[AGENT_UPLOAD_DIR]}"
[ -n "${V[AGENT_LOG_DIR]:-}" ] && chk_dir AGENT_LOG_DIR "${V[AGENT_LOG_DIR]}"
if [ -n "${V[AGENT_KEY_PATH]:-}" ]; then
  chk_dir AGENT_KEY_PATH "${V[AGENT_KEY_PATH]}"
  KEY_FILE=${V[AGENT_KEY_PATH]}/secret.key
  if [ "$EUID" -ne 0 ] && [ ! -x "${V[AGENT_KEY_PATH]}" ]; then
    warn KEY "cannot inspect secret.key as uid $EUID (no access to ${V[AGENT_KEY_PATH]}, as intended); run with sudo for this check"
  elif [ -L "$KEY_FILE" ] || [ ! -f "$KEY_FILE" ]; then err KEY "secret.key missing or not a regular file: $KEY_FILE"
  elif [ ! -r "$KEY_FILE" ] && [ "$EUID" -ne 0 ]; then
    m=$(mode_of "$KEY_FILE"); info KEY "secret.key present ($m); content not readable as uid $EUID (expected for non-members)"
  else
    m=$(mode_of "$KEY_FILE"); set -- $m
    sz=$(stat -c %s -- "$KEY_FILE"); lines=$(wc -l <"$KEY_FILE")
    [ "$sz" -gt 0 ] || err KEY "secret.key is empty"
    [ "$lines" -le 1 ] || warn KEY "secret.key has $lines lines (expected one line)"
    [ "$2" = 640 ] || err KEY "secret.key mode must be 0640 ($m)"
    [ "${1%%:*}" = root ] || err KEY "secret.key must be owned by root ($m)"
    if [ -n "$AS_USER" ] && g=$(id -gn -- "$AS_USER" 2>/dev/null) && [ "${1#*:}" != "$g" ]; then
      err KEY "secret.key group must be the run user's group '$g' ($m)"; fi
    ok KEY "secret.key present ($m, $sz bytes, content not shown)"
  fi
fi

# ---------------------------------------------------------------- access as the run user
if [ -n "$AS_USER" ]; then
  if [ "$EUID" -ne 0 ]; then err ACCESS "--as $AS_USER needs root (run with sudo)"
  elif ! uid=$(id -u -- "$AS_USER" 2>/dev/null); then err ACCESS "user does not exist: $AS_USER"
  else
    if [ "$uid" -eq 0 ]; then err ACCESS "run user must be a regular user, not root: $AS_USER"
    else ok ACCESS "run user $AS_USER uid=$uid groups=$(id -Gn -- "$AS_USER" | tr ' ' ,)"; fi
    sh=$(getent passwd -- "$AS_USER" | cut -d: -f7)
    case $sh in /usr/sbin/nologin|/sbin/nologin|/usr/bin/false|/bin/false) ok ACCESS "run user shell $sh (no login)";;
      *) err ACCESS "run user $AS_USER has a login shell '$sh' (expected nologin)";; esac
    [ "$(id -G -- "$AS_USER" | wc -w)" -eq 1 ] || err ACCESS "run user $AS_USER has supplementary groups ($(id -Gn -- "$AS_USER" | tr ' ' ,)); expected its own group only"
    for g in sudo admin wheel; do
      id -Gn -- "$AS_USER" | tr ' ' '\n' | grep -qx "$g" && err ACCESS "run user $AS_USER is in privileged group '$g'"
    done
    can() { setpriv --reuid "$AS_USER" --regid "$AS_USER" --init-groups --inh-caps=-all -- test "$1" "$2" 2>/dev/null; }
    need() { # label flag path
      if can "$2" "$3"; then ok ACCESS "$AS_USER can $1: $3"; else err ACCESS "$AS_USER cannot $1: $3"; fi; }
    deny() { # label flag path
      if can "$2" "$3"; then err ACCESS "$AS_USER should not be able to $1: $3"; else ok ACCESS "$AS_USER cannot $1 (as intended): $3"; fi; }
    [ -n "$BIN" ] && { need execute -x "$BIN"; deny "write binary" -w "$BIN"; }
    [ -n "${V[AGENT_HOME]:-}" ] && deny "write AGENT_HOME" -w "${V[AGENT_HOME]}"
    for k in AGENT_UPLOAD_DIR AGENT_LOG_DIR; do
      [ -n "${V[$k]:-}" ] && { need "read $k" -r "${V[$k]}"; need "write $k" -w "${V[$k]}"; need "enter $k" -x "${V[$k]}"; }
    done
    if [ -n "$KEY_FILE" ]; then
      need "enter AGENT_KEY_PATH" -x "${V[AGENT_KEY_PATH]}"
      deny "write AGENT_KEY_PATH" -w "${V[AGENT_KEY_PATH]}"
      need "read secret.key" -r "$KEY_FILE"; deny "write secret.key" -w "$KEY_FILE"
    fi
  fi
else
  info ACCESS "run-user access not checked (use --as USER as root)"
fi

# ---------------------------------------------------------------- port
if [ "$PORT_CHECK" -eq 1 ] && [[ ${V[AGENT_PORT]:-} =~ ^[0-9]+$ ]]; then
  if ! l=$(ss -H -ltn "sport = :${V[AGENT_PORT]}" 2>&1); then err PORT "ss failed: $l"
  elif [ -n "$l" ]; then err PORT "tcp/${V[AGENT_PORT]} is already LISTEN (another process holds it): $(printf '%s' "$l" | awk '{print $4}' | paste -sd' ' -)"
  else ok PORT "tcp/${V[AGENT_PORT]} is free"; fi
fi

if [ "$ERRORS" -gt 0 ]; then out "[RESULT] FAIL errors=$ERRORS warnings=$WARNS"; exit 1; fi
out "[RESULT] OK errors=0 warnings=$WARNS"
if [ "$EMIT" -eq 1 ]; then
  for k in $PATH_KEYS $EXP_KEYS $OPT_KEYS; do [ -n "${V[$k]:-}" ] && printf '%s=%s\n' "$k" "${V[$k]}"; done
fi
exit 0
