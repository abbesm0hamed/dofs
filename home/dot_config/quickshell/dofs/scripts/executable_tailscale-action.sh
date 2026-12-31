#!/bin/bash
# Tailscale bar actions shared by the bar module and IPC. Prints one short
# confirmation line on success; errors go to stderr for the caller to surface.
set -uo pipefail

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

first_line() {
    printf '%s\n' "$1" | awk 'NF { print; exit }'
}

run_tailscale() {
    local output status url
    output="$(timeout --kill-after=1s 15s tailscale "$@" 2>&1)"
    status=$?
    if [ "$status" -eq 0 ]; then
        return 0
    fi
    if grep -qiE 'access denied|permission denied|must be root|not root' <<<"$output"; then
        fail "Tailscale requires local operator permission. Run sudo tailscale $1 in a terminal."
    fi
    # A logged-out daemon may only generate its login link during `up`.
    if [[ $1 == up ]]; then
        url="$(auth_url)"
        if [[ -z $url ]]; then
            url="$(awk '$1 ~ /^https:\/\// && NF == 1 {print $1; exit}' <<<"$output")"
        fi
        if [[ -n $url ]]; then open_login "$url"; fi
    fi
    if [[ $status == 124 || $status == 137 ]]; then
        fail "Tailscale command timed out"
    fi
    [[ $output != *https://* ]] || fail "Tailscale failed. Run tailscale up in a terminal."
    fail "$(first_line "${output:-Tailscale command failed}")"
}

auth_url() {
    local raw
    raw="$(timeout --kill-after=1s 5s tailscale status --json 2>/dev/null)"
    jq -r '.AuthURL // empty' <<<"$raw" 2>/dev/null || true
}

open_app() {
    [[ $1 =~ ^https://[^[:space:]]+$ ]] || fail "Invalid Tailscale login URL"
    command -v helium >/dev/null || fail "Helium is not installed"
    timeout 5s niri msg action spawn -- helium "--app=$1" >/dev/null 2>&1 || fail "Could not open Helium"
}

open_login() {
    open_app "$1"
    printf '%s\n' "Opened Tailscale login"
    exit 0
}

action="${1:-}"
if [[ $action == toggle ]]; then
    case "${2:-}" in
        running) action=down ;;
        stopped) action=up ;;
        needslogin|needsmachineauth|noauth)
            url="$(auth_url)"
            if [[ -n $url ]]; then open_login "$url"; fi
            action=up
            ;;
        *) fail "Cannot toggle Tailscale in the current state" ;;
    esac
fi

case "$action" in
    dashboard)
        url="$(auth_url)"
        if [[ -n $url ]]; then open_login "$url"; fi
        open_app "https://login.tailscale.com/admin/machines"
        printf '%s\n' "Opened Tailscale dashboard"
        ;;
    up)
        run_tailscale up --timeout=10s
        printf '%s\n' "Tailscale connected"
        ;;
    down)
        run_tailscale down
        printf '%s\n' "Tailscale disconnected"
        ;;
    copy)
        ip="${2:-}"
        [ -n "$ip" ] || fail "No Tailscale IP available"
        command -v wl-copy >/dev/null 2>&1 || fail "wl-copy is not installed"
        printf '%s' "$ip" | wl-copy -- || fail "Could not copy to clipboard"
        printf '%s\n' "Copied Tailscale IP"
        ;;
    *)
        fail "Usage: tailscale-action.sh {dashboard|toggle STATE|up|down|copy IP}"
        ;;
esac
