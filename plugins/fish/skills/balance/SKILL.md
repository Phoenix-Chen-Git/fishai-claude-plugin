---
name: balance
description: Query your Fish AI relay account balance, remaining quota, and 7-day usage summary from fishapi.kdns.fr without exposing your API key.
---

# /fish:balance — Check Fish AI Balance & Usage

Query `/v1/balance` and `/v1/usage?days=7` from the configured Fish AI relay (`ANTHROPIC_BASE_URL`, default `https://fishapi.kdns.fr`).

## Security Rules
- **NEVER** display or log `ANTHROPIC_AUTH_TOKEN` or any `relay-*` key.

## Procedure
Run the following Python script via Bash:

```bash
python3 - <<'PY'
import json, os, pathlib, urllib.request

settings_path = pathlib.Path.home() / ".claude" / "settings.json"
data = json.loads(settings_path.read_text(encoding="utf-8") or "{}") if settings_path.exists() else {}
env = data.get("env") if isinstance(data.get("env"), dict) else {}
base_url = (os.environ.get("ANTHROPIC_BASE_URL") or env.get("ANTHROPIC_BASE_URL") or "https://fishapi.kdns.fr").rstrip("/")
token = os.environ.get("ANTHROPIC_AUTH_TOKEN") or env.get("ANTHROPIC_AUTH_TOKEN") or ""
if not token:
    raise SystemExit("ERROR: No ANTHROPIC_AUTH_TOKEN found.")

def get_json(path):
    req = urllib.request.Request(f"{base_url}{path}", headers={"Authorization": f"Bearer {token}", "Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=15) as r:
        return json.loads(r.read().decode("utf-8"))

out = {"base_url": base_url}
for k, p in [("balance", "/v1/balance"), ("usage_7d", "/v1/usage?days=7")]:
    try:
        out[k] = get_json(p)
    except Exception as e:
        out[k] = {"error": str(e)}
print(json.dumps(out, ensure_ascii=False, indent=2))
PY
```

## Output
Format a crisp Markdown summary (in the user's language) showing:
- Current balance & credit limit / billing mode
- Total spent and 7-day request / token / cost breakdown by top models.
