#!/bin/bash
# Run from the reconnected RDP session on the trial boot only.
set -euo pipefail
[[ $EUID == 0 && $# == 0 ]] || { echo 'Usage: sudo ./confirm-rdp.sh' >&2; exit 1; }
shopt -s nullglob
armed=(/root/broadcom-driver-backup/trial-full.*/armed)
[[ ${#armed[@]} == 1 ]] || { echo 'Expected one active trial.' >&2; exit 1; }
exec /usr/bin/python3 -I "${armed[0]%/*}/rdp-guard.py" confirm
