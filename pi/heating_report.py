#!/usr/bin/env python3
"""Génère un PDF chauffage pro (courbes matplotlib) pour Salon.

Usage:
  python3 heating_report.py --history /path/history.json --out /path/out.pdf
  # ou stdin JSON historique + résumé

Le JSON attendu (stdin ou --history) :
{
  "hours24": [ {"at": "...", "temp": 21.2, "humidity": 45}, ... ],
  "days": [ {"day":"2026-10-21","min":20,"max":23,"avg":21.5,"samples":12,"avgHumidity":45}, ... ],
  "overallMin": 20, "overallMax": 23.5, "overallAvg": 21.8,
  "sampleCount": 120,
  "from": "2026-10-21", "to": "2026-10-27",
  "generatedAt": "..."
}
"""
from __future__ import annotations

import argparse
import json
import sys
from datetime import datetime
from io import BytesIO
from pathlib import Path

try:
    import matplotlib

    matplotlib.use("Agg")
    import matplotlib.dates as mdates
    import matplotlib.pyplot as plt
    from matplotlib.backends.backend_pdf import PdfPages
except ImportError as e:
    sys.stderr.write(f"matplotlib manquant: {e}\n")
    sys.exit(2)


SAND = "#e4c39a"
SAND_DIM = "#b08962"
INK = "#0a0e16"
PANEL = "#121a28"
TEXT = "#f2f5fa"
MUTED = "#9aa8ba"
ACCENT = "#6ea8ff"
OK = "#8fcf9a"
BG = "#0c1018"


def _parse_at(s: str) -> datetime:
    s = (s or "").replace("Z", "+00:00")
    try:
        return datetime.fromisoformat(s)
    except Exception:
        return datetime.utcnow()


def _style_ax(ax, title: str):
    ax.set_facecolor(PANEL)
    ax.set_title(title, color=SAND, fontsize=12, pad=10, loc="left")
    ax.tick_params(colors=MUTED, labelsize=8)
    for spine in ax.spines.values():
        spine.set_color("#2a3444")
    ax.yaxis.label.set_color(MUTED)
    ax.xaxis.label.set_color(MUTED)
    ax.grid(True, color="#2a3444", alpha=0.55, linewidth=0.6)
    ax.set_axisbelow(True)


def build_pdf(data: dict, out_path: Path) -> None:
    samples = data.get("hours24") or []
    days = data.get("days") or []
    out_path.parent.mkdir(parents=True, exist_ok=True)

    fig = plt.figure(figsize=(8.27, 11.69), facecolor=BG)  # A4 portrait
    fig.suptitle(
        "SALON  ·  Rapport chauffage",
        color=SAND,
        fontsize=14,
        fontweight="bold",
        y=0.98,
    )
    subtitle = (
        f"Du {data.get('from', '—')} au {data.get('to', '—')}  ·  "
        f"{data.get('sampleCount', 0)} mesures  ·  "
        f"généré {data.get('generatedAt', '')[:16].replace('T', ' ')}"
    )
    fig.text(0.5, 0.955, subtitle, ha="center", color=MUTED, fontsize=8)

    # KPI boxes
    kpis = [
        ("Min", data.get("overallMin"), "°C", ACCENT),
        ("Max", data.get("overallMax"), "°C", SAND),
        ("Moy.", data.get("overallAvg"), "°C", OK),
        ("Mesures", data.get("sampleCount"), "", SAND_DIM),
    ]
    for i, (label, val, unit, color) in enumerate(kpis):
        axk = fig.add_axes([0.07 + i * 0.23, 0.88, 0.20, 0.055])
        axk.set_facecolor(PANEL)
        for spine in axk.spines.values():
            spine.set_color("#2a3444")
        axk.set_xticks([])
        axk.set_yticks([])
        txt = "—" if val is None else (f"{val:.1f}{unit}" if unit else f"{int(val)}")
        axk.text(0.08, 0.62, label.upper(), color=MUTED, fontsize=7, transform=axk.transAxes)
        axk.text(0.08, 0.18, txt, color=color, fontsize=13, fontweight="bold", transform=axk.transAxes)
        axk.plot([0.08, 0.28], [0.88, 0.88], color=color, lw=2, transform=axk.transAxes)

    # 24h curve
    ax1 = fig.add_axes([0.09, 0.52, 0.84, 0.30])
    _style_ax(ax1, "Température — dernières 24 heures")
    ax1.set_ylabel("°C", fontsize=9)
    if len(samples) >= 2:
        xs = [_parse_at(s.get("at", "")) for s in samples]
        ys = [float(s.get("temp", 0)) for s in samples]
        ax1.fill_between(xs, ys, alpha=0.18, color=SAND)
        ax1.plot(xs, ys, color=SAND, lw=1.8, solid_capstyle="round")
        ax1.xaxis.set_major_formatter(mdates.DateFormatter("%H:%M"))
        ax1.xaxis.set_major_locator(mdates.HourLocator(interval=3))
        fig.autofmt_xdate(rotation=0, ha="center")
        # humidity secondary if present
        hum = [(s.get("humidity"), _parse_at(s.get("at", ""))) for s in samples if s.get("humidity") is not None]
        if len(hum) >= 2:
            ax1b = ax1.twinx()
            ax1b.set_ylabel("% hum.", color=ACCENT, fontsize=8)
            ax1b.tick_params(colors=ACCENT, labelsize=7)
            ax1b.plot([h[1] for h in hum], [h[0] for h in hum], color=ACCENT, lw=1.1, alpha=0.75)
            ax1b.spines["right"].set_color("#2a3444")
    else:
        ax1.text(0.5, 0.5, "Pas assez de mesures 24 h", ha="center", va="center", color=MUTED, transform=ax1.transAxes)

    # 7-day avg line + min/max band
    ax2 = fig.add_axes([0.09, 0.22, 0.84, 0.24])
    _style_ax(ax2, "Synthèse 7 jours (min → max, point = moyenne)")
    ax2.set_ylabel("°C", fontsize=9)
    day_pts = [d for d in days if int(d.get("samples") or 0) > 0]
    if day_pts:
        labels = [d.get("day", "")[5:] for d in day_pts]  # MM-DD
        mins = [float(d["min"]) for d in day_pts]
        maxs = [float(d["max"]) for d in day_pts]
        avgs = [float(d["avg"]) for d in day_pts]
        x = list(range(len(day_pts)))
        ax2.fill_between(x, mins, maxs, color=SAND, alpha=0.22)
        ax2.plot(x, avgs, color=SAND, lw=2, marker="o", markersize=5)
        ax2.scatter(x, mins, color=ACCENT, s=18, zorder=3)
        ax2.scatter(x, maxs, color=OK, s=18, zorder=3)
        ax2.set_xticks(x)
        ax2.set_xticklabels(labels, fontsize=8)
        ax2.legend(
            ["Moyenne", "Min", "Max"],
            loc="upper right",
            fontsize=7,
            frameon=False,
            labelcolor=MUTED,
        )
    else:
        ax2.text(0.5, 0.5, "Aucune donnée journalière", ha="center", va="center", color=MUTED, transform=ax2.transAxes)

    # Day table
    ax3 = fig.add_axes([0.09, 0.04, 0.84, 0.15])
    ax3.set_facecolor(BG)
    ax3.axis("off")
    ax3.set_title("Détail par jour", color=SAND, fontsize=11, loc="left", pad=8)
    if days:
        rows = []
        for d in days:
            n = int(d.get("samples") or 0)
            if n == 0:
                rows.append([d.get("day", ""), "—", "—", "—", "—", "0"])
            else:
                hum = d.get("avgHumidity")
                rows.append(
                    [
                        d.get("day", ""),
                        f"{float(d['min']):.1f}°",
                        f"{float(d['max']):.1f}°",
                        f"{float(d['avg']):.1f}°",
                        f"{hum:.0f} %" if hum is not None else "—",
                        str(n),
                    ]
                )
        table = ax3.table(
            cellText=rows,
            colLabels=["Jour", "Min", "Max", "Moy.", "Hum.", "N"],
            loc="center",
            cellLoc="center",
        )
        table.auto_set_font_size(False)
        table.set_fontsize(7.5)
        table.scale(1, 1.25)
        for (r, c), cell in table.get_celld().items():
            cell.set_edgecolor("#2a3444")
            if r == 0:
                cell.set_facecolor(PANEL)
                cell.get_text().set_color(SAND)
                cell.get_text().set_fontweight("bold")
            else:
                cell.set_facecolor(BG if r % 2 == 0 else PANEL)
                cell.get_text().set_color(TEXT)

    fig.text(
        0.5,
        0.012,
        "Source : sonde température salon (historique local) — pas un compteur d’énergie radiateur",
        ha="center",
        color=MUTED,
        fontsize=7,
    )

    with PdfPages(out_path) as pdf:
        pdf.savefig(fig, facecolor=fig.get_facecolor())
    plt.close(fig)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--history", help="Fichier JSON d’entrée")
    ap.add_argument("--out", required=True, help="PDF de sortie")
    args = ap.parse_args()
    if args.history:
        data = json.loads(Path(args.history).read_text(encoding="utf-8"))
    else:
        data = json.load(sys.stdin)
    build_pdf(data, Path(args.out))
    print(args.out)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
