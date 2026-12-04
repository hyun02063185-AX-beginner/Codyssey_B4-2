#!/bin/bash
# setup-lab.sh - rebuild the B4-2 lab on a Mac with OrbStack (run on the Mac, from the repo root).
#
# usage: scripts/setup-lab.sh --zip PATH [--key-file PATH] [--create-machine]
#   --zip PATH        provided agent-app-leak.zip (downloaded again from Codyssey; kept OUTSIDE the repo)
#   --key-file PATH   one-line file with the official test key string (OUTSIDE the repo; never printed).
#                     Omit to keep an already installed key (or leave the key missing = BLOCKED).
#   --create-machine  create b4-2-lab as ubuntu:noble if it does not exist (otherwise: stop)
# The target is always the OrbStack machine b4-2-lab (no other machine is accepted); its hostname is checked.
#
# Safe to re-run: guest-setup.sh checks every conflict (symlinks, a different binary or key, a run user
# with a login shell or extra groups) BEFORE changing anything, never deletes data, and backs up tools.
# Does NOT run the provided app, publish ports or change any other machine.

set -euo pipefail
export LC_ALL=C
ZIP_SHA=249c9c2841718cb29ef2ed680668f328f5ee253354090225347e130a2e456641
X86_SHA=7e0a19cfa80ece6b547a5008273661f0d4d71e526e96b51e0d0f341dd1bb3e40
ARM_SHA=2edd8eb1b6ae40ac611afe880b864f0399ff0977bfd72d9d0fd98aa41ca6d1ff
readonly MACHINE=b4-2-lab
ZIP=""; KEY=""; CREATE=0
REPO=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)

say() { printf '[setup-lab] %s\n' "$*"; }
die() { printf '[setup-lab] ERROR %s\n' "$*" >&2; exit 1; }
while [ $# -gt 0 ]; do
  case $1 in
    --zip) ZIP=${2:?}; shift 2;; --key-file) KEY=${2:?}; shift 2;;
    --machine) [ "${2:-}" = "$MACHINE" ] || die "only $MACHINE is allowed (refusing '${2:-}')"; shift 2;;
    --create-machine) CREATE=1; shift;;
    -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0;;
    *) die "unknown argument: $1";;
  esac
done
[ -n "$ZIP" ] && [ -f "$ZIP" ] || die "--zip PATH is required (file not found: '$ZIP')"
command -v orbctl >/dev/null || die "orbctl not found (install/start OrbStack)"
real() { python3 -I -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"; }   # follows every symlink
inside_repo() { local p; p=$(real "$1") && [[ $p == /* ]] || die "cannot resolve the real path of $1 (python3 needed)"
  [[ $p == "$REPO" || $p == "$REPO"/* ]]; }
inside_repo "$ZIP" && die "the ZIP must stay outside the repository (real path $(real "$ZIP"))"
if [ -n "$KEY" ]; then
  [ -f "$KEY" ] || die "--key-file not found: $KEY"
  inside_repo "$KEY" && die "the key file must stay outside the repository (real path $(real "$KEY"))"
  [ "$(wc -c <"$KEY")" -gt 0 ] && [ "$(wc -c <"$KEY")" -le 4096 ] || die "--key-file must be 1-4096 bytes"
fi

# ---------------------------------------------------------------- provided ZIP
got=$(shasum -a 256 "$ZIP" | cut -d' ' -f1)
[ "$got" = "$ZIP_SHA" ] || die "ZIP sha256 $got != expected $ZIP_SHA (re-download it)"
say "ZIP sha256 OK"

# ---------------------------------------------------------------- machine
say "OrbStack $(orbctl version 2>/dev/null | head -1)"
orbctl status >/dev/null 2>&1 || die "orbctl status failed (is OrbStack running? use a normal host terminal)"
if ! orbctl info "$MACHINE" >/dev/null 2>&1; then
  [ "$CREATE" -eq 1 ] || die "machine $MACHINE does not exist (add --create-machine to create it)"
  case $(uname -m) in x86_64) arch=amd64;; arm64) arch=arm64;; *) die "unknown host arch $(uname -m)";; esac
  say "creating $MACHINE (ubuntu:noble, $arch)"
  orbctl create --arch "$arch" ubuntu:noble "$MACHINE"
fi
orbctl info "$MACHINE" | grep -q '^State: running' || orbctl start "$MACHINE"
GHOST=$(orbctl run -m "$MACHINE" hostname)
[ "$GHOST" = "$MACHINE" ] || die "guest hostname is '$GHOST', expected $MACHINE; not touching it"
GARCH=$(orbctl run -m "$MACHINE" uname -m)
case $GARCH in
  x86_64) ENTRY=agent-leak-app-x86; WANT=$X86_SHA;;
  aarch64) ENTRY=agent-leak-app-arm64; WANT=$ARM_SHA;;
  *) die "unsupported guest arch $GARCH";;
esac
say "machine $MACHINE (hostname $GHOST) guest arch $GARCH -> $ENTRY"

# ---------------------------------------------------------------- stage files in the guest (stdin; push/pull fail on 2.2.1)
G=$(orbctl run -m "$MACHINE" mktemp -d /tmp/b42-stage.XXXXXX)
[[ $G =~ ^/tmp/b42-stage\.[A-Za-z0-9]{6}$ ]] || die "unexpected stage dir: $G"
cleanup() { orbctl run -m "$MACHINE" rm -rf -- "$G" >/dev/null 2>&1 || true; }
trap cleanup EXIT
put() { orbctl run -m "$MACHINE" bash -c "umask 077; cat > '$G/$2'" <"$1"; }
unzip -p "$ZIP" "$ENTRY" | orbctl run -m "$MACHINE" bash -c "umask 077; cat > '$G/agent-leak-app'"
for f in bin/monitor.sh bin/run-agent.sh bin/check-env.sh bin/supervise.py config/agent-app.env.example \
         tests/fake-agent.py tests/monitor-selftest.sh tests/exec-fail-fixture scripts/guest-setup.sh; do
  put "$REPO/$f" "$(basename "$f")"
done
[ -n "$KEY" ] && put "$KEY" secret.key
say "staged in $MACHINE:$G"

# ---------------------------------------------------------------- apply in the guest (root)
orbctl run -m "$MACHINE" sudo -n bash "$G/guest-setup.sh" "$G" "$WANT"
say "done. Next: docs/lab-guide.md"
