#!/usr/bin/env python3
"""Portraits 1ère équipe LS — déjà sur fond noir : crop bust, sans croquer le maillot."""
from __future__ import annotations

import json
import re
import unicodedata
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "tmp" / "ls-raw"
OUT = ROOT / "assets" / "players" / "ls"
PAGE = "https://www.lausanne-sport.ch/pages/teams?team=herren-1"
UA = "SalonKiosk/1.0 (+local; roster photos)"

SKIP = {
    "stephane-henchoz",
    "nicolas-chappuis",
    "gilles-yapi-yapo",
    "florent-delay",
    "julien-maison",
    "corentin-cornet",
    "adam-crump",
    "kieran-fie",
    "david-meyer",
    "filipe-vieira",
    "michael-custodio",
    "emmanuel-zaccaria",
}


def slugify(s: str) -> str:
    s = s.strip().lower()
    s = unicodedata.normalize("NFKD", s)
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = re.sub(r"[^a-z0-9]+", "-", s).strip("-")
    return s


def fetch(url: str) -> bytes:
    req = Request(url, headers={"User-Agent": UA, "Accept": "*/*"})
    with urlopen(req, timeout=90) as r:
        return r.read()


def parse_slug_from_url(url: str) -> str | None:
    m = re.search(r"-ls-([a-z0-9\-]+?)(?:-\d+)?\.(?:webp|png|jpe?g)", url, re.I)
    if not m:
        return None
    return m.group(1).strip("-")


def display_name(slug: str) -> str:
    return " ".join(p.capitalize() for p in slug.split("-") if p)


def collect_urls_from_page(html: str) -> dict[str, str]:
    urls = re.findall(
        r"https://storage\.aico\.swiss/[^\"'\\s>]+-ls-[^\"'\\s>]+",
        html,
    )
    by_slug: dict[str, str] = {}
    for u in urls:
        u = u.replace("&amp;", "&")
        if "footer" in u or ".svg" in u:
            continue
        key = parse_slug_from_url(u)
        if not key or key in SKIP:
            continue
        prev = by_slug.get(key)
        if prev is None or ("-1." in u and "-1." not in prev):
            by_slug[key] = u
    return by_slug


def bust_crop(img: Image.Image) -> Image.Image:
    """Crop tête + torse ; fond déjà noir — aucun chroma (évite trous maillot)."""
    img = img.convert("RGBA")
    w, h = img.size
    # Portraits LS 2:3 — garde haut du buste
    out = img.crop((int(w * 0.08), int(h * 0.02), int(w * 0.92), int(h * 0.72)))
    canvas = Image.new("RGBA", out.size, (0, 0, 0, 255))
    canvas.paste(out, (0, 0), out)
    canvas.thumbnail((640, 800), Image.Resampling.LANCZOS)
    return canvas


def main() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)

    cache = ROOT / "tmp" / "ls-player-urls.json"
    if cache.exists():
        by_slug = json.loads(cache.read_text(encoding="utf-8"))
        print(f"cache {len(by_slug)} urls", flush=True)
    else:
        html = fetch(PAGE).decode("utf-8", errors="replace")
        by_slug = collect_urls_from_page(html)
        print(f"page {len(by_slug)} urls", flush=True)
        if len(by_slug) < 10:
            seed = ROOT / "scripts" / "ls_player_urls_seed.json"
            if seed.exists():
                by_slug = json.loads(seed.read_text(encoding="utf-8"))
                print(f"seed {len(by_slug)} urls", flush=True)

    for key, url in sorted(by_slug.items()):
        if key in SKIP:
            continue
        raw_path = RAW / f"{key}.webp"
        out_path = OUT / f"{key}.png"
        print(f"- {display_name(key)} → {key}.png", flush=True)
        if not raw_path.exists() or raw_path.stat().st_size < 1000:
            raw_path.write_bytes(fetch(url))
        cut = bust_crop(Image.open(raw_path))
        cut.save(out_path, "PNG")
        print(f"  ok {out_path.stat().st_size // 1024} KB {cut.size}", flush=True)

    lines = [f"{k}|{display_name(k)}" for k in sorted(by_slug) if k not in SKIP]
    (OUT / "index.txt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"done {len(lines)} players", flush=True)


if __name__ == "__main__":
    main()
