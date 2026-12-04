#!/usr/bin/env python3
"""Portraits Gottéron 26/27 — carte bust rectangulaire (pas de détourage maillot)."""
from __future__ import annotations

import html as html_lib
import re
import unicodedata
from pathlib import Path
from urllib.request import Request, urlopen

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "tmp" / "fribourg-raw"
OUT = ROOT / "assets" / "players" / "fribourg"
PAGE = "https://www.gotteron.ch/fr/Principale/Equipe-26-27"
UA = "SalonKiosk/1.0 (+local; roster photos)"


def slug(name: str) -> str:
    s = html_lib.unescape(name).strip().lower()
    s = unicodedata.normalize("NFKD", s)
    s = "".join(c for c in s if not unicodedata.combining(c))
    s = re.sub(r"[^a-z0-9]+", "-", s).strip("-")
    return s


def fetch(url: str) -> bytes:
    req = Request(url, headers={"User-Agent": UA, "Accept": "*/*"})
    with urlopen(req, timeout=60) as r:
        return r.read()


def media_full(src: str) -> str:
    src = html_lib.unescape(src)
    if src.startswith("/"):
        src = "https://www.gotteron.ch" + src
    if "?" in src:
        src = src.split("?", 1)[0]
    return src


def card_bust(img: Image.Image) -> Image.Image:
    """Carte 3:4 pleine : silhouette Gottéron collée sur fond carte (style LS)."""
    import numpy as np

    w, h = img.size
    # Zone joueur (droite) — les PNG Gottéron sont déjà détourés sur noir
    region = img.crop((int(w * 0.32), 0, w, int(h * 0.90))).convert("RGBA")
    arr = np.asarray(region).copy()
    rgb = arr[:, :, :3].astype(np.int16)
    r, g, b = rgb[:, :, 0], rgb[:, :, 1], rgb[:, :, 2]
    # Trous / fond = noir quasi pur uniquement (garde maillot sombre/bleu)
    empty = (r + g + b) < 18
    arr[:, :, 3] = np.where(empty, 0, 255)
    subject = Image.fromarray(arr, "RGBA")
    bbox = subject.getbbox()
    if bbox:
        subject = subject.crop(bbox)

    tw, th = 480, 640
    # Fond carte : bleu nuit Gottéron (plein cadre, comme photo LS)
    canvas = Image.new("RGBA", (tw, th), (12, 18, 48, 255))
    # Légère lueur centrale
    glow = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
    from PIL import ImageDraw

    draw = ImageDraw.Draw(glow)
    draw.ellipse(
        (int(tw * 0.05), int(th * 0.08), int(tw * 0.95), int(th * 0.75)),
        fill=(40, 55, 120, 90),
    )
    canvas = Image.alpha_composite(canvas, glow)

    scale = min((tw * 0.96) / subject.width, (th * 0.96) / subject.height)
    nw, nh = max(1, int(subject.width * scale)), max(1, int(subject.height * scale))
    subject = subject.resize((nw, nh), Image.Resampling.LANCZOS)
    x = (tw - nw) // 2
    y = th - nh  # ancré en bas (bust)
    canvas.paste(subject, (x, y), subject)
    return canvas



def main() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)

    page = fetch(PAGE).decode("utf-8", errors="replace")
    rx = re.compile(
        r'<a class="player-preview[^"]*"[\s\S]*?'
        r'<img[^>]+src="([^"]+)"[^>]*alt="([^"]+)"',
        re.I,
    )
    players = []
    for m in rx.finditer(page):
        src, alt = m.group(1), html_lib.unescape(m.group(2)).strip()
        if alt:
            players.append((alt, media_full(src)))

    print(f"{len(players)} joueurs Fribourg (cartes)", flush=True)
    for name, url in players:
        key = slug(name)
        raw_path = RAW / f"{key}.png"
        out_path = OUT / f"{key}.png"
        print(f"- {name} → {key}.png", flush=True)
        if not raw_path.exists() or raw_path.stat().st_size < 1000:
            raw_path.write_bytes(fetch(url))
        cut = card_bust(Image.open(raw_path))
        cut.save(out_path, "PNG")
        print(f"  ok {out_path.stat().st_size // 1024} KB {cut.size}", flush=True)

    (OUT / "index.txt").write_text(
        "\n".join(f"{slug(n)}|{n}" for n, _ in players) + "\n",
        encoding="utf-8",
    )
    print("done", flush=True)


if __name__ == "__main__":
    main()
