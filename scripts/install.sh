#!/usr/bin/env bash
# Installs (or updates) the Debian chroot on a Magisk-rooted phone over adb.
#   scripts/install.sh debian13-arm64.tar.gz   # first install
#   scripts/install.sh                         # later: update scripts/service only, keep Debian as is
set -euo pipefail
cd "$(dirname "$0")"
TAR=${1:-}
[ -z "$TAR" ] || [ -f "$TAR" ] || { echo "error: $TAR not found"; exit 1; }

[ "$(adb get-state 2>/dev/null)" = device ] || { echo "error: no phone in adb (enable USB debugging, accept the prompt)"; exit 1; }
if ! adb shell su -c id 2>/dev/null | grep -q 'uid=0'; then
  echo "error: no root for adb. On the phone: Magisk -> Superuser -> allow 'Shell', then run this again."; exit 1
fi

S=/data/local/tmp/a50-linux
adb shell "rm -rf $S && mkdir -p $S"
adb push -q phone/bin phone/service.d phone/termux-debian phone/install-phone.sh $S/
[ -z "$TAR" ] || { echo "- pushing $TAR"; adb push -q "$TAR" $S/debian.tar.gz; }
adb shell su -c "sh $S/install-phone.sh"
