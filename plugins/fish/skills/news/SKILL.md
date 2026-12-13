---
name: news
description: Fetch the latest announcements, discounts, and model pricing updates from the Fish AI relay (fishapi.kdns.fr).
---

# /fish:news — Fish AI Relay Announcements

Fetch live announcements from `/v1/announcements` on the configured Fish AI relay (`ANTHROPIC_BASE_URL`, default `https://fishapi.kdns.fr`).

## Security Rules
- **NEVER** print or expose `ANTHROPIC_AUTH_TOKEN`.

## Procedure
```bash
python3 - <<'PY'
import json, os, pathlib, urllib.request

settings_path = pathlib.Path.home() / ".claude" / "settings.json"
data = json.loads(settings_path.read_text(encoding="utf-8") or "{}") if settings_path.exists() else {}
env = data.get("env") if isinstance(data.get("env"), dict) else {}
base_url = (os.environ.get("ANTHROPIC_BASE_URL") or env.get("ANTHROPIC_BASE_URL") or "https://fishapi.kdns.fr").rstrip("/")
token = os.environ.get("ANTHROPIC_AUTH_TOKEN") or env.get("ANTHROPIC_AUTH_TOKEN") or ""
headers = {"Accept": "application/json"}
if token:
    headers["Authorization"] = f"Bearer {token}"

req = urllib.request.Request(f"{base_url}/v1/announcements", headers=headers)
with urllib.request.urlopen(req, timeout=15) as r:
    print(r.read().decode("utf-8"))
PY
```

## Output
Display the announcements cleanly with title, date, and full details.
