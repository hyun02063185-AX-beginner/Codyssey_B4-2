#!/bin/bash
# guest-setup.sh - B4-2 app layout inside the dedicated Linux machine (run as root IN the guest b4-2-lab).
# Normally called by scripts/setup-lab.sh on the Mac; can be re-run any time (idempotent).
#
# usage: sudo bash guest-setup.sh STAGE_DIR EXPECTED_BINARY_SHA256
#   STAGE_DIR holds: agent-leak-app, monitor.sh, run-agent.sh, check-env.sh, supervise.py,
#                    agent-app.env.example, fake-agent.py, monitor-selftest.sh, exec-fail-fixture,
#                    and optionally secret.key (never printed)
#
# Phase 1 checks these conflicts and changes NOTHING if one is found: wrong hostname, a symlink at any
# target path (or the backup dir), a non-regular file where a file goes, an installed binary with another
# sha256, an installed secret.key with other content, an existing run user that is uid 0, has a login shell,
# extra groups or another primary group. Phase 2 then applies. The final preflight (check-env.sh) runs after
# phase 2: a missing key or a kept, modified /etc/default/agent-app is reported there (exit 1) after the tools
# were installed; nothing is deleted in that case. Never destroys data: upload_files, /var/log/agent-app and experiment records are
# not touched; an existing /etc/default/agent-app that differs is kept (the new version is written next to
# it); tool scripts that differ are backed up to /var/backups/agent-app/<name>.<time>.<pid> first.
# No B4-1 users/groups/ACL/SSH/UFW settings are created. Nothing is started.

set -euo pipefail
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
STAGE=${1:?stage dir}; WANT=${2:?expected sha256}
readonly HOST_WANT=b4-2-lab RU=agent-runner H=/opt/agent-app
TS=$(date +%Y%m%dT%H%M%S)
BK=/var/backups/agent-app
CHANGED=0

say() { printf '[guest-setup] %s\n' "$*"; }
die() { printf '[guest-setup] ERROR %s\n' "$*" >&2; exit 1; }
[ "$EUID" -eq 0 ] || die "must run as root"
[ -d "$STAGE" ] || die "stage dir missing: $STAGE"
[[ $WANT =~ ^[0-9a-f]{64}$ ]] || die "expected sha256 malformed"
. /etc/os-release; say "guest: $PRETTY_NAME $(uname -m) hostname $(hostname)"

# ================================================================ phase 1: checks only (no changes)
[ "$(hostname)" = "$HOST_WANT" ] || die "hostname is '$(hostname)', expected $HOST_WANT; nothing changed"
DIRS=("$H" "$H/bin" "$H/upload_files" "$H/api_keys" /var/log/agent-app /var/lib/agent-lab
      /var/lib/agent-lab/experiments /opt/agent-lab /opt/agent-lab/tests /etc/default)
B=$H/agent-leak-app; K=$H/api_keys/secret.key; E=/etc/default/agent-app
TOOLS=("monitor.sh:$H/bin/monitor.sh" "run-agent.sh:$H/bin/run-agent.sh" "check-env.sh:$H/bin/check-env.sh"
       "supervise.py:$H/bin/supervise.py" "fake-agent.py:/opt/agent-lab/tests/fake-agent.py"
       "monitor-selftest.sh:/opt/agent-lab/tests/monitor-selftest.sh"
       "exec-fail-fixture:/opt/agent-lab/tests/exec-fail-fixture")
for f in agent-leak-app agent-app.env.example "${TOOLS[@]%%:*}"; do
  [ -f "$STAGE/$f" ] && [ ! -L "$STAGE/$f" ] || die "staged file missing: $f; nothing changed"
done
for d in "${DIRS[@]}"; do
  [ -L "$d" ] && die "refusing symlink: $d; nothing changed"
  [ -e "$d" ] && [ ! -d "$d" ] && die "not a directory: $d; nothing changed"
done
for f in "$B" "$K" "$E" "$E.b42-new" "${TOOLS[@]#*:}"; do
  [ -L "$f" ] && die "refusing symlink: $f; nothing changed"
  [ -e "$f" ] && [ ! -f "$f" ] && die "not a regular file: $f; nothing changed"
done
got=$(sha256sum "$STAGE/agent-leak-app" | cut -d' ' -f1)
[ "$got" = "$WANT" ] || die "staged binary sha256 $got != expected $WANT; nothing changed"
if [ -e "$B" ]; then
  cur=$(sha256sum "$B" | cut -d' ' -f1)
  [ "$cur" = "$WANT" ] || die "$B exists with a different sha256 ($cur); not replacing. Inspect it first; nothing changed"
fi
if [ -f "$STAGE/secret.key" ] && [ -e "$K" ]; then
  cmp -s "$STAGE/secret.key" "$K" || die "$K exists with different content; not replacing; nothing changed"
fi
if getent passwd "$RU" >/dev/null; then
  [ "$(id -u "$RU")" -ne 0 ] || die "$RU has uid 0; nothing changed"
  sh=$(getent passwd "$RU" | cut -d: -f7)
  case $sh in /usr/sbin/nologin|/sbin/nologin|/usr/bin/false|/bin/false) ;; *) die "$RU exists with login shell '$sh'; fix it by hand; nothing changed";; esac
  [ "$(id -G "$RU" | wc -w)" -eq 1 ] || die "$RU exists with extra groups ($(id -Gn "$RU")); fix it by hand; nothing changed"
  [ "$(id -gn "$RU")" = "$RU" ] && [ "$(id -g "$RU")" -ne 0 ] || die "$RU exists with primary group '$(id -gn "$RU")' (expected $RU); fix it by hand; nothing changed"
fi
for d in /var/backups "$BK"; do
  [ -L "$d" ] && die "refusing symlink: $d; nothing changed"
  [ -e "$d" ] && [ ! -d "$d" ] && die "not a directory: $d; nothing changed"
done
say "checks OK (no conflicts)"

# ================================================================ phase 2: apply
# ---------------------------------------------------------------- packages (only if missing)
need_pkgs=()
command -v pstree >/dev/null || need_pkgs+=(psmisc)
command -v file >/dev/null || need_pkgs+=(file)
if [ ${#need_pkgs[@]} -gt 0 ]; then
  say "installing ${need_pkgs[*]}"
  apt-get update -qq || die "apt-get update failed; stopping (no package installed)"
  DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${need_pkgs[@]}" >/dev/null || die "apt-get install failed"
fi

# ---------------------------------------------------------------- run user (regular, no sudo, no login)
if ! getent passwd "$RU" >/dev/null; then
  useradd --system --user-group --create-home --home-dir /var/lib/$RU --shell /usr/sbin/nologin "$RU"
  say "created user $RU"; CHANGED=1
else
  say "user $RU exists (checked: no login shell, no extra groups; not modified)"
fi

# ---------------------------------------------------------------- directories (contents never touched)
mkd() { # path owner group mode
  if [ -d "$1" ]; then
    cur=$(stat -c '%U:%G %a' "$1")
    if [ "$cur" != "$2:$3 ${4#0}" ]; then chown "$2:$3" "$1"; chmod "$4" "$1"; say "adjusted $1 ($cur -> $2:$3 $4)"; CHANGED=1
    else say "ok $1 ($cur)"; fi
  else
    install -d -o "$2" -g "$3" -m "$4" "$1"; say "created $1 ($2:$3 $4)"; CHANGED=1
  fi
}
mkd $H root root 0755
mkd $H/bin root root 0755
mkd $H/upload_files $RU $RU 0750
mkd $H/api_keys root $RU 0750
mkd /var/log/agent-app $RU $RU 0755
mkd /var/lib/agent-lab root root 0755
mkd /var/lib/agent-lab/experiments root root 0755
mkd /opt/agent-lab root root 0755
mkd /opt/agent-lab/tests root root 0755

# ---------------------------------------------------------------- binary (verified in phase 1, never overwritten)
if [ -e "$B" ]; then
  chown root:$RU "$B"; chmod 0750 "$B"; say "ok $B (sha256 matches)"
else
  install -o root -g $RU -m 0750 "$STAGE/agent-leak-app" "$B"; say "installed $B"; CHANGED=1
fi
say "binary: $(file -b "$B" | cut -d, -f1-2)"

# ---------------------------------------------------------------- secret.key root:<run group> 0640 (content never printed)
if [ -f "$STAGE/secret.key" ] && [ ! -e "$K" ]; then
  install -o root -g $RU -m 0640 "$STAGE/secret.key" "$K"; say "installed $K (content not shown)"; CHANGED=1
elif [ -e "$K" ]; then
  chown root:$RU "$K"; chmod 0640 "$K"; say "ok $K (content unchanged, not shown)"
else
  say "WARNING $K missing and no key staged (pass --key-file to setup-lab.sh)"
fi

# ---------------------------------------------------------------- env file (keep an existing one)
if [ ! -e "$E" ]; then
  install -o root -g root -m 0644 "$STAGE/agent-app.env.example" "$E"; say "installed $E"; CHANGED=1
elif cmp -s "$STAGE/agent-app.env.example" "$E"; then
  chown root:root "$E"; chmod 0644 "$E"; say "ok $E (identical)"
else
  install -o root -g root -m 0644 "$STAGE/agent-app.env.example" "$E.b42-new"
  say "WARNING $E differs from the repo version; kept it, new version written to $E.b42-new (compare with diff)"
fi

# ---------------------------------------------------------------- tools (backup before replace)
put() { # src dst
  if [ -e "$2" ] && cmp -s "$1" "$2"; then chown root:root "$2"; chmod 0755 "$2"; say "ok $2 (identical)"; return; fi
  if [ -e "$2" ]; then
    install -d -m 0700 $BK; bk="$BK/$(basename "$2").$TS.$$"
    cp -p "$2" "$bk"; say "backup $2 -> $bk"
  fi
  install -o root -g root -m 0755 "$1" "$2"; say "installed $2"; CHANGED=1
}
for t in "${TOOLS[@]}"; do put "$STAGE/${t%%:*}" "${t#*:}"; done

# ---------------------------------------------------------------- verify (static; nothing is started)
say "changed=$CHANGED"
say "preflight (paths only; experiment values are given per run):"
$H/bin/check-env.sh --paths-only --as $RU || die "preflight failed"
