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
priority = [preferred, "gpt-6.3-astra", "gpt-6.2-sol", "swe-2-1", "minimax-m4", "premium-gemini-4-argon", "premium-claude-sonnet-5-5", "premium-claude-opus-5-5"]
items.sort(key=lambda m: (priority.index(m["id"]) if m["id"] in priority else 999, m["id"]))
ids = [m["id"] for m in items]
default_model = preferred if preferred in ids else ids[0]
def pick_alias(cands):
    return next((c for c in cands if c in ids), default_model)
options = []
for m in items:
    disc = (m.get("billing") or {}).get("discount_label")
    row = {"model": m["id"], "label": m.get("display_name") or m["id"]}
    if disc:
        row["description"] = f"Fish AI · {disc}"
    options.append(row)

env = data.get("env") if isinstance(data.get("env"), dict) else {}
env.pop("ANTHROPIC_MODEL", None)
env["ANTHROPIC_DEFAULT_OPUS_MODEL"] = default_model
env["ANTHROPIC_DEFAULT_SONNET_MODEL"] = pick_alias(["gpt-6.2-sol", "premium-claude-sonnet-5-5", default_model])
env["ANTHROPIC_DEFAULT_HAIKU_MODEL"] = pick_alias(["swe-2-1", "minimax-m4", default_model])
data["env"] = env
data["model"] = default_model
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
