"""Переводит песни в OGG для плейлиста матча: python tools/music.py <папка с песнями>

Имя файла «Автор - Название» становится подписью в плеере. Готовые треки пропускаются.
"""
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

TARGET = Path(__file__).resolve().parent.parent / "audio" / "playlist"
FORMATS = {".m4a", ".mp3", ".flac", ".wav", ".ogg", ".opus"}


def convert(source):
    # «Автор- Название» и «Автор -Название» приводим к общему виду.
    name = re.sub(r"\s+-\s*|\s*-\s+", " - ", source.stem, count=1)
    target = TARGET / f"{name}.ogg"
    if target.exists():
        return None
    # Имя .part не даёт принять за готовый трек файл, запись которого прервали.
    part = target.with_name(target.name + ".part")
    result = subprocess.run(
        ["ffmpeg", "-v", "error", "-nostdin", "-y", "-i", str(source), "-vn", "-map_metadata", "-1",
         "-c:a", "libvorbis", "-q:a", "2", "-f", "ogg", str(part)],
        capture_output=True, text=True, encoding="utf-8", errors="replace")
    if result.returncode:
        part.unlink(missing_ok=True)
        return f"{source.name}: {result.stderr.strip()}"
    part.replace(target)
    return None


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    songs = sorted(p for p in Path(sys.argv[1]).iterdir() if p.suffix.lower() in FORMATS)
    TARGET.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(os.cpu_count()) as pool:
        errors = [error for error in pool.map(convert, songs) if error]
    print(f"Песен в папке: {len(songs)}, треков в плейлисте: {len(list(TARGET.glob('*.ogg')))}")
    if errors:
        sys.exit("\n".join(errors))


if __name__ == "__main__":
    main()
