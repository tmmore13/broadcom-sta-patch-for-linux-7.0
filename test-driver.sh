#!/usr/bin/env bash
set -euo pipefail
here=$(dirname -- "$0")
if (( $# == 0 )); then
    "$here/collect-diagnostics.sh"
    echo 'PASS: saved wls5 journals parsed; runtime untested.'
elif [[ $# == 2 && $1 == --active ]]; then
    exec "$here/benchmark-driver.sh" "$@"
else
    echo 'Usage: test-driver.sh [--active private-IPv4]' >&2
    exit 2
fi
