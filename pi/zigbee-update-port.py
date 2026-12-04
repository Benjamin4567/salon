#!/usr/bin/env python3
"""Met à jour serial.port / serial.adapter dans configuration.yaml Zigbee2MQTT."""
from __future__ import annotations

import re
import sys
from pathlib import Path


def main() -> int:
    if len(sys.argv) < 3:
        print("usage: zigbee-update-port.py <config.yaml> <port> [adapter]", file=sys.stderr)
        return 2
    cfg = Path(sys.argv[1])
    port = sys.argv[2].strip()
    adapter = (sys.argv[3] if len(sys.argv) > 3 else "auto").strip() or "auto"
    text = cfg.read_text(encoding="utf-8") if cfg.exists() else ""

    if "serial:" not in text:
        text += f"\nserial:\n  port: {port}\n  adapter: {adapter}\n"
    else:
        if re.search(r"(?m)^\s*port:\s*.*$", text):
            text = re.sub(r"(?m)^(\s*)port:\s*.*$", rf"\1port: {port}", text, count=1)
        else:
            text = re.sub(r"(?m)^(serial:\s*)$", rf"\1\n  port: {port}", text, count=1)
        if re.search(r"(?m)^\s*adapter:\s*.*$", text):
            text = re.sub(
                r"(?m)^(\s*)adapter:\s*.*$", rf"\1adapter: {adapter}", text, count=1
            )
        else:
            text = re.sub(
                r"(?m)^(\s*)port:\s*.*$",
                rf"\g<0>\n\1adapter: {adapter}",
                text,
                count=1,
            )

    cfg.parent.mkdir(parents=True, exist_ok=True)
    cfg.write_text(text, encoding="utf-8")
    print(f"dongle {port} adapter {adapter}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
