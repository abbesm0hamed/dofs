#!/usr/bin/env bash

# sysinfo.sh - Print a summary of the current machine's hardware and OS specs

set -euo pipefail

# Force a stable locale so command output parsing is predictable
export LC_ALL=C

# Color output helpers (only when writing to a terminal and NO_COLOR is unset)
if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    log() { printf "\033[0;34m==> %s\033[0m\n" "$1"; }
    section() { printf "\n\033[1;36m## %s\033[0m\n" "$1"; }
else
    log() { printf "==> %s\n" "$1"; }
    section() { printf "\n## %s\n" "$1"; }
fi
row() { printf "  %-16s %s\n" "$1:" "$2"; }

has() { command -v "$1" &>/dev/null; }

# Read a DMI attribute, falling back to "Unknown" if missing or empty
dmi() {
    local val
    val=$(cat "/sys/class/dmi/id/$1" 2>/dev/null || true)
    printf '%s' "${val:-Unknown}"
}

vendor=$(dmi sys_vendor)
model=$(dmi product_name)
board=$(dmi board_name)
bios=$(dmi bios_version)
chassis=$(dmi chassis_type)
[ "$chassis" = "Unknown" ] && chassis=""

section "System"
row "Hostname" "$(hostname)"
row "Hardware" "$vendor $model"
row "Board" "$board"
row "BIOS" "$bios"
case "$chassis" in
    8|9|10|11|14) row "Chassis" "Laptop" ;;
    3|4|5|6|7|13|15|16) row "Chassis" "Desktop" ;;
    17|23) row "Chassis" "Server" ;;
    *) row "Chassis" "Unknown" ;;
esac

section "Operating System"
row "OS" "$(grep -E '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d= -f2- | tr -d '"' || echo "Unknown")"
row "Kernel" "$(uname -r)"
row "Architecture" "$(uname -m)"
if has uptime; then
    row "Uptime" "$(uptime -p 2>/dev/null || uptime)"
fi

section "CPU"
if has lscpu; then
    cpu_model=$(lscpu | awk -F: '/Model name/ {gsub(/^ +/, "", $2); print $2; exit}')
    sockets=$(lscpu | awk -F: '/^Socket\(s\)/ {gsub(/^ +/, "", $2); print $2; exit}')
    cores=$(lscpu | awk -F: '/^Core\(s\) per socket/ {gsub(/^ +/, "", $2); print $2; exit}')
    threads=$(lscpu | awk -F: '/^Thread\(s\) per core/ {gsub(/^ +/, "", $2); print $2; exit}')
    maxmhz=$(lscpu | awk -F: '/CPU max MHz/ {gsub(/^ +/, "", $2); print $2; exit}')
    row "Model" "${cpu_model:-Unknown}"
    row "Topology" "${sockets:-?} socket(s), ${cores:-?} core(s)/socket, ${threads:-?} thread(s)/core"
    row "Logical CPUs" "$(nproc 2>/dev/null || echo "?")"
    if [ -n "${maxmhz:-}" ]; then
        row "Max frequency" "${maxmhz} MHz"
    fi
else
    row "Model" "$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ //' || echo "Unknown")"
fi

section "Memory"
if has free; then
    total=$(free -h | awk '/^Mem:/ {print $2}' || true)
    used=$(free -h | awk '/^Mem:/ {print $3}' || true)
    available=$(free -h | awk '/^Mem:/ {print $7}' || true)
    swap_total=$(free -h | awk '/^Swap:/ {print $2}' || true)
    swap_used=$(free -h | awk '/^Swap:/ {print $3}' || true)
    row "RAM" "$used used / $available available / $total total"
    row "Swap" "$swap_used used / $swap_total total"
fi
if has dmidecode && sudo -n true 2>/dev/null; then
    mem_type=$(sudo -n dmidecode -t memory 2>/dev/null | awk -F: '/^[[:space:]]*Type:/ && $2 !~ /Unknown|Other/ {gsub(/^[[:space:]]+/, "", $2); print $2; exit}' || true)
    if [ -n "${mem_type:-}" ]; then
        row "Type" "$mem_type"
    fi
fi

section "Storage"
if has lsblk; then
    lsblk -d -o NAME,SIZE,MODEL,TRAN 2>/dev/null | sed 's/^/  /' || true
else
    row "Disks" "lsblk not available"
fi

section "Graphics"
if has lspci; then
    gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed 's/^[0-9a-f:.]* //' || true)
    if [ -n "$gpu" ]; then
        printf '%s\n' "$gpu" | sed 's/^/  /'
    else
        row "GPU" "None detected"
    fi
else
    row "GPU" "lspci not available"
fi

section "Display"
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
    if has wlr-randr; then
        wlr-randr 2>/dev/null | grep -E '^\S|current' | sed 's/^/  /' | sed -n '1,10p' || true
    elif has swaymsg; then
        swaymsg -t get_outputs 2>/dev/null | grep -E '"name"|"current_mode"|"active"' | sed 's/^ */  /' | sed -n '1,10p' || true
    else
        row "Outputs" "Wayland session (no query tool available)"
    fi
elif [ -n "${DISPLAY:-}" ] && has xrandr; then
    xrandr 2>/dev/null | grep -E 'connected|\*' | sed 's/^/  /' | sed -n '1,10p' || true
else
    row "Outputs" "No active display server"
fi

section "Network"
if has lspci; then
    adapters=$(lspci 2>/dev/null | grep -iE 'network controller|ethernet controller|wireless' | sed 's/^[0-9a-f:.]* //' || true)
    if [ -n "$adapters" ]; then
        printf '%s\n' "$adapters" | sed 's/^/  /'
    else
        row "Adapters" "None detected"
    fi
else
    row "Adapters" "lspci not available"
fi

section "Battery"
if has upower; then
    bat=$(upower -e 2>/dev/null | grep -i battery | sed -n '1p' || true)
    if [ -n "$bat" ]; then
        upower -i "$bat" 2>/dev/null | grep -E 'model:|state:|energy-full:|capacity:' \
            | sed 's/^ *//; s/^/  /' || row "Battery" "Details unavailable"
    else
        row "Battery" "No battery present"
    fi
else
    row "Battery" "upower not available"
fi

echo
log "Done."
