#!/bin/bash
# guest-setup.sh - B4-2 app layout inside the dedicated Linux machine (run as root IN the guest).
# Normally called by scripts/setup-lab.sh on the Mac; can be re-run any time (idempotent).
#
# usage: sudo bash guest-setup.sh STAGE_DIR EXPECTED_BINARY_SHA256
#   STAGE_DIR holds: agent-leak-app, monitor.sh, run-agent.sh, check-env.sh, agent-app.env.example,
#                    fake-agent.py, monitor-selftest.sh, and optionally secret.key (never printed)
#
# Never destroys data: upload_files, /var/log/agent-app and experiment records are not touched;
# an existing binary or secret.key with different content stops the script instead of being replaced;
# an existing /etc/default/agent-app that differs is kept (the new version is written next to it);
# tool scripts that differ are backed up to /var/backups/agent-app/ before being replaced.
# No B4-1 users/groups/ACL/SSH/UFW settings are created. Nothing is started.

set -euo pipefail
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
STAGE=${1:?stage dir}; WANT=${2:?expected sha256}
RU=agent-runner
H=/opt/agent-app
TS=$(date +%Y%m%dT%H%M%S)
BK=/var/backups/agent-app
CHANGED=0

say() { printf '[guest-setup] %s\n' "$*"; }
die() { printf '[guest-setup] ERROR %s\n' "$*" >&2; exit 1; }
[ "$EUID" -eq 0 ] || die "must run as root"
[ -d "$STAGE" ] || die "stage dir missing: $STAGE"
[[ $WANT =~ ^[0-9a-f]{64}$ ]] || die "expected sha256 malformed"
. /etc/os-release; say "guest: $PRETTY_NAME $(uname -m)"

# ---------------------------------------------------------------- packages (only if missing)
need_pkgs=()
command -v pstree >/dev/null || need_pkgs+=(psmisc)
command -v file >/dev/null || need_pkgs+=(file)
if [ ${#need_pkgs[@]} -gt 0 ]; then
  say "installing ${need_pkgs[*]}"
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${need_pkgs[@]}" >/dev/null
fi

# ---------------------------------------------------------------- run user (regular, no sudo)
if ! getent passwd "$RU" >/dev/null; then
  useradd --system --user-group --create-home --home-dir /var/lib/$RU --shell /usr/sbin/nologin "$RU"
  say "created user $RU"; CHANGED=1
else
  say "user $RU exists (not modified)"
fi
[ "$(id -u "$RU")" -ne 0 ] || die "$RU has uid 0"
for g in sudo admin wheel; do if id -Gn "$RU" | tr ' ' '\n' | grep -qx "$g"; then die "$RU is in group $g"; fi; done

# ---------------------------------------------------------------- directories (contents never touched)
mkd() { # path owner group mode
  if [ -L "$1" ]; then die "refusing symlink: $1"; fi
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

# ---------------------------------------------------------------- binary (verify, never overwrite)
got=$(sha256sum "$STAGE/agent-leak-app" | cut -d' ' -f1)
[ "$got" = "$WANT" ] || die "staged binary sha256 $got != expected $WANT"
B=$H/agent-leak-app
if [ -e "$B" ]; then
  cur=$(sha256sum "$B" | cut -d' ' -f1)
  [ "$cur" = "$WANT" ] || die "$B exists with a different sha256 ($cur); not replacing. Inspect it first."
  chown root:$RU "$B"; chmod 0750 "$B"; say "ok $B (sha256 matches)"
else
  install -o root -g $RU -m 0750 "$STAGE/agent-leak-app" "$B"; say "installed $B"; CHANGED=1
fi
say "binary: $(file -b "$B" | cut -d, -f1-2)"

# ---------------------------------------------------------------- secret.key (content never printed)
K=$H/api_keys/secret.key
if [ -f "$STAGE/secret.key" ]; then
  if [ -e "$K" ]; then
    cmp -s "$STAGE/secret.key" "$K" || die "$K exists with different content; not replacing."
    chown root:$RU "$K"; chmod 0640 "$K"; say "ok $K (content unchanged, not shown)"
  else
    install -o root -g $RU -m 0640 "$STAGE/secret.key" "$K"; say "installed $K (content not shown)"; CHANGED=1
  fi
elif [ -e "$K" ]; then
  chown root:$RU "$K"; chmod 0640 "$K"; say "ok $K (kept; no key staged)"
else
  say "WARNING $K missing and no key staged (pass --key-file to setup-lab.sh)"
fi

# ---------------------------------------------------------------- env file (keep an existing one)
E=/etc/default/agent-app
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
  if [ -e "$2" ]; then install -d -m 0700 $BK; cp -p "$2" "$BK/$(basename "$2").$TS"; say "backup $2 -> $BK/$(basename "$2").$TS"; fi
  install -o root -g root -m 0755 "$1" "$2"; say "installed $2"; CHANGED=1
}
put "$STAGE/monitor.sh"   $H/bin/monitor.sh
put "$STAGE/run-agent.sh" $H/bin/run-agent.sh
put "$STAGE/check-env.sh" $H/bin/check-env.sh
put "$STAGE/fake-agent.py" /opt/agent-lab/tests/fake-agent.py
put "$STAGE/monitor-selftest.sh" /opt/agent-lab/tests/monitor-selftest.sh

# ---------------------------------------------------------------- verify (static; nothing is started)
say "changed=$CHANGED"
say "preflight (paths only; experiment values are not decided yet):"
$H/bin/check-env.sh --paths-only --as $RU || die "preflight failed"
