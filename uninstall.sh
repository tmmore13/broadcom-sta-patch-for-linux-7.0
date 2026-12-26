#!/bin/bash
set -euo pipefail
exec "$(dirname "$(realpath "$0")")/restore-driver.sh" "$@"
