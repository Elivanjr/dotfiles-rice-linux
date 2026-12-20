#!/usr/bin/env python3
"""Lista handlers MIME instalados e altera uma associação via xdg-mime."""

from __future__ import annotations

import configparser
import datetime as dt
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


GROUPS = [
    ("images", "Imagens", ".jpg .jpeg .png .gif .webp .bmp .svg .tif .tiff .avif", [
        "image/jpeg", "image/png", "image/gif", "image/webp", "image/bmp",
        "image/svg+xml", "image/tiff", "image/avif",
    ]),
    ("video", "Vídeos", ".mp4 .mkv .webm .avi .mov .mpeg .mpg .3gp", [
        "video/mp4", "video/x-matroska", "video/webm", "video/x-msvideo",
        "video/quicktime", "video/mpeg", "video/3gpp",
    ]),
    ("audio", "Áudio", ".mp3 .m4a .aac .ogg .opus .flac .wav .mid", [
        "audio/mpeg", "audio/mp4", "audio/aac", "audio/ogg", "audio/opus",
        "audio/flac", "audio/x-flac", "audio/wav", "audio/x-wav", "audio/midi",
    ]),
    ("pdf", "Documentos PDF", ".pdf", ["application/pdf"]),
    ("documents", "Documentos", ".odt .doc .docx .ods .xls .xlsx .odp .ppt .pptx .rtf", [
        "application/vnd.oasis.opendocument.text",
        "application/msword", "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "application/vnd.oasis.opendocument.spreadsheet", "application/vnd.ms-excel",
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "application/vnd.oasis.opendocument.presentation", "application/vnd.ms-powerpoint",
        "application/vnd.openxmlformats-officedocument.presentationml.presentation", "application/rtf",
    ]),
    ("text", "Texto e código", ".txt .md .csv .json .xml .yaml .yml .py .sh .qml", [
        "text/plain", "text/markdown", "text/csv", "application/json", "application/xml",
        "text/xml", "application/x-yaml", "text/x-python", "text/x-shellscript",
    ]),
    ("archives", "Arquivos compactados", ".zip .7z .rar .tar .gz .bz2 .xz .zst", [
        "application/zip", "application/x-7z-compressed", "application/vnd.rar",
        "application/x-rar", "application/x-tar", "application/gzip",
        "application/x-bzip2", "application/x-xz", "application/zstd",
    ]),
    ("folders", "Pastas", "diretórios", ["inode/directory"]),
    ("web", "Páginas web", ".html .htm .xhtml", ["text/html", "application/xhtml+xml"]),
]

APP_DIRS = [
    (Path("/usr/share/applications"), "system"),
    (Path("/var/lib/flatpak/exports/share/applications"), "flatpak"),
    (Path.home() / ".local/share/flatpak/exports/share/applications", "flatpak"),
    (Path.home() / ".local/share/applications", "user"),
]

# Honor the active environment's application search path (notably NixOS).
for data_dir in os.environ.get("XDG_DATA_DIRS", "").split(os.pathsep):
    applications = Path(data_dir) / "applications"
    if data_dir and applications not in {root for root, _ in APP_DIRS}:
        APP_DIRS.append((applications, "system"))


def run(args: list[str]) -> str:
    try:
        p = subprocess.run(args, text=True, stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, check=False, timeout=20)
        return p.stdout.strip() if p.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def desktop_id(path: Path, root: Path) -> str:
    return str(path.relative_to(root)).replace(os.sep, "-")


def read_desktop(path: Path, root: Path, source: str) -> dict | None:
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    parser.optionxform = str
    try:
        parser.read(path, encoding="utf-8")
        entry = parser["Desktop Entry"]
    except (OSError, KeyError, configparser.Error):
        return None
    if entry.get("Type", "Application") != "Application":
        return None
    if entry.get("Hidden", "false").lower() == "true" or entry.get("NoDisplay", "false").lower() == "true":
        return None
    mimes = [m for m in entry.get("MimeType", "").split(";") if m]
    if not mimes:
        return None

    exec_line = entry.get("Exec", "")
    if source == "flatpak" or "flatpak/exports/share/applications" in str(path):
        origin = "Flatpak"
    elif ".appimage" in exec_line.lower() or str(Path.home() / "Applications") in exec_line:
        origin = "AppImage"
    elif source == "system":
        origin = "System"
    else:
        origin = "Local"

    return {
        "id": desktop_id(path, root),
        "name": entry.get("Name", path.stem),
        "mimes": mimes,
        "origin": origin,
        "path": str(path),
        "exec": exec_line,
        "priority": 0,
    }


def installed_apps(include_paths: bool = False) -> list[dict]:
    apps: dict[str, dict] = {}
    system_paths: list[Path] = []
    flatpak_ids = {
        line.split()[0]
        for line in run(["flatpak", "list", "--app", "--columns=application,name"]).splitlines()
        if line.strip()
    }

    for priority, (root, source) in enumerate(APP_DIRS):
        if not root.is_dir():
            continue
        for path in root.rglob("*.desktop"):
            if source == "system":
                system_paths.append(path)
            app = read_desktop(path, root, source)
            if not app:
                continue
            app["priority"] = priority
            previous = apps.get(app["id"])
            if previous is None or priority < previous["priority"]:
                apps[app["id"]] = app

    # Também reconhece integrações locais de AppImage fora da pasta padrão.
    app_dir = Path.home() / "Applications"
    if app_dir.is_dir():
        for path in app_dir.rglob("*.desktop"):
            app = read_desktop(path, app_dir, "user")
            if not app:
                continue
            app["origin"] = "AppImage"
            app["priority"] = -1
            apps[app["id"]] = app

    has_pacman = shutil.which("pacman") is not None
    foreign = ({line.split()[0] for line in run(["pacman", "-Qm"]).splitlines() if line.split()}
               if has_pacman else set())
    owners: dict[str, str] = {}
    if system_paths and has_pacman:
        output = run(["pacman", "-Qo", *map(str, system_paths)])
        for line in output.splitlines():
            match = re.match(r"(.+?) is owned by ([^ ]+) ([^ ]+)$", line)
            if match:
                owners[match.group(1)] = match.group(2)

    for app in apps.values():
        desktop_app_id = app["id"].removesuffix(".desktop")
        if desktop_app_id in flatpak_ids:
            app["origin"] = "Flatpak"
            app["package"] = desktop_app_id
        if app["origin"] == "System" and has_pacman:
            owner = owners.get(app["path"], "")
            app["package"] = owner
            if owner in foreign:
                app["origin"] = "AUR / foreign"
        if not include_paths:
            app.pop("path", None)
        app.pop("exec", None)
        app.pop("priority", None)

    return sorted(apps.values(), key=lambda a: a["name"].casefold())


def query_default(mime: str) -> str:
    return run(["xdg-mime", "query", "default", mime])


def catalog() -> dict:
    apps = installed_apps()
    groups = []
    for group_id, title, extensions, mimes in GROUPS:
        formats = []
        for mime in mimes:
            default = query_default(mime)
            formats.append({
                "mime": mime,
                "default": default,
                "apps": [a for a in apps if mime in a["mimes"]],
            })
        groups.append({"id": group_id, "title": title, "extensions": extensions,
                       "mimes": formats})
    return {"groups": groups}


def set_default(mime: str, app_id: str) -> None:
    apps = {app["id"]: app for app in installed_apps(include_paths=True)
            if mime in app["mimes"]}
    app = apps.get(app_id)
    if app is None:
        raise ValueError("O aplicativo não declara suporte a esse formato.")

    config_home = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    mimeapps = config_home / "mimeapps.list"
    config_home.mkdir(parents=True, exist_ok=True)
    if mimeapps.exists():
        stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        backup = mimeapps.with_name(f"mimeapps.list.bak.{stamp}")
        shutil.copy2(mimeapps, backup)

    app_dir = Path.home() / "Applications"
    desktop_path = Path(app["path"])
    if app_dir in desktop_path.parents:
        data_home = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
        applications = data_home / "applications"
        applications.mkdir(parents=True, exist_ok=True)
        target = applications / app_id
        if target.exists():
            stamp = dt.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
            shutil.copy2(target, target.with_name(target.name + f".bak.{stamp}"))
        shutil.copy2(desktop_path, target)

    p = subprocess.run(["xdg-mime", "default", app_id, mime], text=True,
                       stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=False)
    if p.returncode:
        raise RuntimeError(p.stderr.strip() or "xdg-mime não conseguiu gravar a associação.")


def main() -> int:
    try:
        if len(sys.argv) == 2 and sys.argv[1] == "list":
            print(json.dumps(catalog(), ensure_ascii=False))
            return 0
        if len(sys.argv) == 4 and sys.argv[1] == "set":
            set_default(sys.argv[2], sys.argv[3])
            print(json.dumps({"ok": True, "default": query_default(sys.argv[2])}, ensure_ascii=False))
            return 0
        print(json.dumps({"error": "uso: default-apps-helper.py list | set <mime> <desktop-id>"}), file=sys.stdout)
        return 2
    except Exception as exc:
        print(json.dumps({"error": str(exc)}, ensure_ascii=False))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
