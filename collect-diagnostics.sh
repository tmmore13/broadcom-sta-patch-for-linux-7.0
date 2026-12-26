#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
if (( $# > 1 )); then
    echo 'Usage: collect-diagnostics.sh [saved-log-directory]' >&2
    exit 2
fi
dir=${1:-"$HOME/broadcom-driver-backup/20261226T041905Z/logs"}
nm=$dir/journal-NetworkManager.redacted
wpa=$dir/journal-wpa_supplicant.redacted
for file in "$nm" "$wpa"; do
    if [[ ! -f $file || ! -r $file || ! -s $file ]]; then
        echo 'Missing, empty or unreadable saved journal.' >&2
        exit 1
    fi
done

# Only fixed labels and integer counters leave this parser.
awk '
FNR == NR {
    if (!/(^|[[:space:]])device \(wls5\): /) next
    nm++
    if (/device \(wls5\): Activation: successful([[:punct:] ]|$)/) success++
    if (/device \(wls5\): Activation: failed( |$)/) failed++
    if (/device \(wls5\): state change: activated -> failed( |$)/) lost++
    next
}
/(^|[[:space:]])wls5: Authentication .*timed out/ { auth++ }
/(^|[[:space:]])wls5: CTRL-EVENT-/ {
    wpa++
    if (/wls5: CTRL-EVENT-CONNECTED( |$)/) connected++
    if (/wls5: CTRL-EVENT-DISCONNECTED( |$)/) {
        disconnected++
        if (/ locally_generated=1( |$)/) local_count++
        if (/ reason=0( |$)/) zero++
        if (/ reason=3( |$)/) three++
    }
    if (/wls5: CTRL-EVENT-ASSOC-REJECT( |$)/) rejected++
    if (/wls5: CTRL-EVENT-ASSOC-REJECT .*status_code=16( |$)/) code16++
    if (/wls5: CTRL-EVENT-SCAN-FAILED( |$)/) scans++
    if (/wls5: CTRL-EVENT-SSID-TEMP-DISABLED( |$)/) disabled++
}
END {
    if (!nm || !wpa) exit 1
    printf "auth_timeout=%d\nstatus_16=%d\n", auth, code16
    printf "nm_activation_success=%d\nnm_activation_failed=%d\nnm_activated_to_failed=%d\n", success, failed, lost
    printf "wpa_connected=%d\nwpa_disconnected=%d\n", connected, disconnected
    printf "disconnect_local=%d\ndisconnect_reason_0=%d\ndisconnect_reason_3=%d\n", local_count, zero, three
    printf "wpa_assoc_rejected=%d\nwpa_scan_failed=%d\nwpa_temp_disabled=%d\n", rejected, scans, disabled
}' "$nm" "$wpa" 2>/dev/null || {
    echo 'Cannot parse both saved journals for wls5.' >&2
    exit 1
}
