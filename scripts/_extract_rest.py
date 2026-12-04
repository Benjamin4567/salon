import json

path = r"C:\Users\benja\.cursor\projects\t-raspberry\agent-transcripts\cdcb097c-2402-4951-acc2-528bce7dfdba\cdcb097c-2402-4951-acc2-528bce7dfdba.jsonl"
best = None
with open(path, "r", encoding="utf-8") as f:
    for line in f:
        if "rest_screen.dart" not in line or "Write" not in line:
            continue
        try:
            o = json.loads(line)
        except Exception:
            continue
        for c in o.get("message", {}).get("content", []):
            if c.get("type") != "tool_use" or c.get("name") != "Write":
                continue
            inp = c.get("input", {})
            p = str(inp.get("path", "")).replace("\\", "/")
            if not p.endswith("rest_screen.dart"):
                continue
            contents = inp.get("contents", "")
            if "_FrameoSlide" in contents or "cadre numérique" in contents:
                continue
            if "_MatchCard" in contents and len(contents) > len(best or ""):
                best = contents

print("best_len", len(best or ""))
if best:
    out = r"t:\raspberry\lib\screens\rest_classic_screen.dart"
    with open(out, "w", encoding="utf-8") as f:
        f.write(best)
    print("written", out)
