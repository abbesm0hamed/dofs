import json
import os
from pathlib import Path


def read_name(path):
    return path.read_text().strip() if path.is_file() else ""


def workspace_image(folder):
    # Match set-theme.sh: declared workspace, then legacy theme-local images.
    config = folder / "wallpapers.conf"
    if config.is_file():
        for line in config.read_text().splitlines():
            if line.startswith("workspace="):
                image = Path.home() / ".config/backgrounds" / line.partition("=")[2]
                if image.is_file():
                    return image
                break
    for stem in ("backgrounds/default-workspace", "backgrounds/workspace", "workspace"):
        for extension in ("jpg", "png", "webp", "jpeg", "JPG", "PNG"):
            image = folder / f"{stem}.{extension}"
            if image.is_file():
                return image
    return None


home = Path.home()
themes = Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config") / "themes"
state = Path(os.environ.get("XDG_STATE_HOME") or home / ".local/state") / "themes"
current = read_name(state / "current_theme") or read_name(themes / "current_theme")
items = []
for folder in sorted(themes.iterdir()) if themes.is_dir() else []:
    if not folder.is_dir() or folder.name.startswith("."):
        continue
    try:
        palette = json.loads((folder / "quickshell-theme.json").read_text())
    except (OSError, ValueError):
        palette = {}
    image = workspace_image(folder)
    items.append(dict(name=folder.name, active=folder.name == current,
                      wallpaper=image.as_uri() if image else "",
                      filename=image.name if image else "",
                      colors=palette if isinstance(palette, dict) else {}))
print(json.dumps(items))
