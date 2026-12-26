#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
if (( $# == 0 )); then
    exec "$(dirname -- "$0")/collect-diagnostics.sh"
fi
if [[ $# != 2 || $1 != --active ]]; then
    echo 'Usage: benchmark-driver.sh [--active private-IPv4]' >&2
    exit 2
fi

# Restrict the optional probe to a literal, directly connected private peer.
if ! python3 - "$2" 2>/dev/null <<'PY'
import ipaddress as ip
import sys
peer = ip.IPv4Address(sys.argv[1])
sys.exit(not any(peer in ip.ip_network(net) for net in
                 ("10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16")))
PY
then
    echo 'Expected an RFC1918 IPv4 address; probe skipped.' >&2
    exit 2
fi
route=$(ip -4 route get "$2" oif wls5 2>/dev/null) || route=
if [[ $route != "$2 dev wls5 "* ]]; then
    echo 'No direct unicast route through wls5; probe skipped.' >&2
    exit 1
fi
status=0
summary=$(ping -4 -n -q -I wls5 -c 10 -i 1 -W 2 -w 15 "$2" 2>/dev/null) || status=$?
awk '
/^[0-9]+ packets transmitted, [0-9]+ received,/ {
    printf "sent=%d\nreceived=%d\n", $1, $4
    if ($1) printf "loss_pct=%.2f\n", 100*($1-$4)/$1
    ok=1
}
/^rtt min\/avg\/max\/mdev = [0-9.\/]+ ms$/ {
    split($4, t, "/")
    printf "mean_rtt_ms=%.3f\n", t[2]
    printf "max_rtt_ms=%.3f\nrtt_mdev_ms=%.3f\n", t[3], t[4]
}
END {exit !ok}' <<<"$summary" || {
    echo 'No ping summary available.' >&2
    exit 1
}
exit "$status"
