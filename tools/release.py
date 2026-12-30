"""Собирает файлы для скачивания в папку release/: python tools/release.py [--local | --publish]

SiftDIK.exe — маленький загрузчик, game-<хеш>.pck — игра, manifest.json — список файлов.
Песни попадают в релиз только из списка tools/songs.txt: одно имя файла без .ogg на строку.
Добавляй туда лишь те, которые можно раздавать. --publish отправляет файлы в GitHub Releases.
--local берёт все песни из audio/playlist: только для проверки у себя.
"""
import hashlib
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RELEASE = ROOT / "release"
PLAYLIST = ROOT / "audio" / "playlist"
SONGS = ROOT / "tools" / "songs.txt"
TAG = "content"
GODOT = [
    Path.home() / "Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe",
    Path("D:/Godot_v4.8/Godot_v4.8-stable_win64_console.exe"),
]


def godot(*args):
    engine = next((path for path in GODOT if path.exists()), None)
    if not engine:
        sys.exit("Godot 4.8 не найден. Проверь пути в tools/release.py.")
    subprocess.run([engine, "--headless", "--path", ROOT, *args], check=True)


def entry(source, prefix=""):
    """Копирует файл под именем с хешем: изменённый файл получает новое имя."""
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    file = f"{prefix}{digest[:16]}{source.suffix}"
    shutil.copyfile(source, RELEASE / file)
    return {"file": file, "size": source.stat().st_size, "sha256": digest}


def songs(everything):
    if everything:
        return [{"name": path.stem, **entry(path)} for path in sorted(PLAYLIST.glob("*.ogg"))]
    if not SONGS.exists():
        return []
    names = [line.strip() for line in SONGS.read_text(encoding="utf-8-sig").splitlines()]
    names = sorted({name for name in names if name and not name.startswith("#")})
    missing = [name for name in names if not (PLAYLIST / f"{name}.ogg").exists()]
    if missing:
        sys.exit("Нет в audio/playlist: " + ", ".join(missing))
    return [{"name": name, **entry(PLAYLIST / f"{name}.ogg")} for name in names]


def build(everything=False):
    shutil.rmtree(RELEASE, ignore_errors=True)
    RELEASE.mkdir(exist_ok=True)
    # Без этого файла Godot импортирует песни из release/ и положит их в игру.
    (RELEASE / ".gdignore").touch()
    godot("--import")
    godot("--export-release", "Launcher", RELEASE / "SiftDIK.exe")
    pack = RELEASE / "game.pck"
    godot("--export-pack", "Game", pack)
    code = (ROOT / "launcher" / "content.gd").read_text(encoding="utf-8")
    manifest = {
        "launcher": int(re.search(r"^const LAUNCHER=(\d+)", code, re.M).group(1)),
        "game": entry(pack, "game-"),
        "songs": songs(everything),
    }
    pack.unlink()
    (RELEASE / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=1), encoding="utf-8")
    print(f"SiftDIK.exe: {(RELEASE / 'SiftDIK.exe').stat().st_size / 2**20:.1f} МБ")
    print(f"{manifest['game']['file']}: {manifest['game']['size'] / 2**20:.1f} МБ")
    print(f"Песен: {len(manifest['songs'])}")


def gh(*args, **options):
    return subprocess.run(["gh", *args], cwd=ROOT, encoding="utf-8", **options)


def publish():
    view = gh("release", "view", TAG, "--json", "assets", capture_output=True)
    if view.returncode and "release not found" not in view.stderr:
        sys.exit(view.stderr)
    if view.returncode:
        gh("release", "create", TAG, "--title", "SiftDIK", "--notes", "Скачайте SiftDIK.exe. Остальное игра загрузит сама.", check=True)
    existing = {asset["name"] for asset in json.loads(view.stdout)["assets"]} if not view.returncode else set()
    files = [path for path in RELEASE.iterdir() if path.suffix in {".pck", ".ogg"} and path.name not in existing]
    # Список отправляем последним: он не должен ссылаться на ещё не загруженные файлы.
    for path in [*files, RELEASE / "SiftDIK.exe", RELEASE / "manifest.json"]:
        gh("release", "upload", TAG, str(path), "--clobber", check=True)


if __name__ == "__main__":
    if sys.argv[1:] not in ([], ["--local"], ["--publish"]):
        sys.exit(__doc__)
    build(sys.argv[1:] == ["--local"])
    if sys.argv[1:] == ["--publish"]:
        publish()
