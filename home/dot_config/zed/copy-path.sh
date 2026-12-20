#!/bin/sh
set -eu

path=${COPY_PATH:?No file selected}
case "$path" in
    "$HOME"/*) path="~${path#"$HOME"}" ;;
esac

copy_path() {
    # Keep the clipboard owner alive when Zed closes the task terminal.
    if [ -n "${WAYLAND_DISPLAY:-}" ]; then
        printf %s "$path" | setsid wl-copy
    else
        printf %s "$path" | xsel --clipboard --input
    fi
}

if copy_path; then
    notify-send -a Zed -e -t 1800 -i edit-copy -- "Copied to clipboard" "$path" || true
else
    notify-send -a Zed -e -t 3500 -i dialog-error -- "Could not copy to clipboard" "$path" || true
    exit 1
fi
