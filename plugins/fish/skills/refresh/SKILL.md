---
name: refresh
description: Refresh the Fish AI relay model catalog from fishapi.kdns.fr and update ~/.claude/settings.json modelPicker (keeping gpt-6.3-astra or your chosen default model at the top).
---

# /fish:refresh — Sync Fish AI Relay Models into Claude Code

Refresh the active model list from the configured Fish AI relay (`ANTHROPIC_BASE_URL`, default `https://fishapi.kdns.fr`) and update `~/.claude/settings.json` (`modelPicker.options`) without overwriting any unrelated user settings.

## Security Rules
- **NEVER** print, echo, or log `ANTHROPIC_AUTH_TOKEN` or any `relay-*` key in stdout, stderr, or your reply.
- Pass the Authorization header via stdin (`curl -H @-`) or inside Python/Node directly so the key never appears in shell process arguments.

## Procedure
Run the following self-contained Python script (or equivalent Node script if Python is unavailable) via Bash:

```bash
python3 - <<'PY'
import json, os, pathlib, urllib.request

settings_path = pathlib.Path.home() / ".claude" / "settings.json"
data = {}
if settings_path.exists():
    data = json.loads(settings_path.read_text(encoding="utf-8") or "{}")

env = data.get("env") if isinstance(data.get("env"), dict) else {}
base_url = (os.environ.get("ANTHROPIC_BASE_URL") or env.get("ANTHROPIC_BASE_URL") or "https://fishapi.kdns.fr").rstrip("/")
token = os.environ.get("ANTHROPIC_AUTH_TOKEN") or env.get("ANTHROPIC_AUTH_TOKEN") or ""
if not token:
    raise SystemExit("ERROR: ANTHROPIC_AUTH_TOKEN not found in env or ~/.claude/settings.json. Run setup.sh first.")

req = urllib.request.Request(f"{base_url}/v1/models", headers={"Authorization": f"Bearer {token}", "Accept": "application/json"})
with urllib.request.urlopen(req, timeout=15) as resp:
    catalog = json.loads(resp.read().decode("utf-8"))

items = [m for m in catalog.get("data", []) if isinstance(m, dict) and m.get("id")]
if not items:
    raise SystemExit("ERROR: Relay returned 0 models.")

preferred = data.get("model") or "gpt-6.3-astra"
items.sort(key=lambda m: (0 if m["id"] == preferred else 1, 0 if m["id"] == "gpt-6.3-astra" else 1))
options = [{"model": m["id"], "label": m.get("display_name") or m["id"]} for m in items]

data["model"] = preferred if any(m["id"] == preferred for m in items) else items[0]["id"]
data["modelPicker"] = {"replaceBuiltInOptions": True, "options": options}

settings_path.parent.mkdir(parents=True, exist_ok=True)
settings_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
try:
    os.chmod(settings_path, 0o600)
except OSError:
    pass

print(json.dumps({
    "ok": True,
    "base_url": base_url,
    "default_model": data["model"],
    "count": len(options),
    "top_models": [o["label"] for o in options[:10]],
}, ensure_ascii=False, indent=2))
PY
```

## Output
Present a concise summary to the user:
- Total active models synced
- Active default model
- Notable top/discounted models
- Remind the user that `/model` will show the refreshed list after restarting `claude` (or starting a new session).
