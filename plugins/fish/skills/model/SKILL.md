---
name: model
description: Set your persistent default Claude Code model in ~/.claude/settings.json (e.g. /fish:model gpt-6.3-astra) and move it to the top of /model.
---

# /fish:model — Set Persistent Default Model

Set a new persistent default model (for example `gpt-6.3-astra`, `gpt-6.2-sol`, `premium-gemini-4-argon`, etc.) in `~/.claude/settings.json` and place it first in `modelPicker.options`.

## Arguments
The user provides a target model ID (e.g. `gpt-6.3-astra`). If omitted, list the top available models from `~/.claude/settings.json` `modelPicker.options` and ask which one to set.

## Security Rules
- **NEVER** print or expose `ANTHROPIC_AUTH_TOKEN`.

## Procedure
Replace `<TARGET_MODEL>` with the requested model ID and run:

```bash
TARGET_MODEL="<TARGET_MODEL>" python3 - <<'PY'
import json, os, pathlib

target = os.environ["TARGET_MODEL"].strip()
settings_path = pathlib.Path.home() / ".claude" / "settings.json"
if not settings_path.exists():
    raise SystemExit("ERROR: ~/.claude/settings.json not found.")
data = json.loads(settings_path.read_text(encoding="utf-8") or "{}")
picker = data.get("modelPicker") if isinstance(data.get("modelPicker"), dict) else {}
opts = picker.get("options") if isinstance(picker.get("options"), list) else []

match = next((o for o in opts if isinstance(o, dict) and o.get("model") == target), None)
if opts and not match:
    # Allow partial match suggestion
    cands = [o.get("model") for o in opts if isinstance(o, dict) and target.lower() in str(o.get("model", "")).lower()]
    raise SystemExit(f"Model '{target}' not found in current modelPicker. Matches: {cands[:10]}. Run /fish:refresh first if it is newly added.")

if match:
    opts = [match] + [o for o in opts if o.get("model") != target]
    picker["options"] = opts
    data["modelPicker"] = picker

data["model"] = target
settings_path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
print(json.dumps({"ok": True, "default_model": target}, ensure_ascii=False))
PY
```

## Output
Confirm the new default model is saved to `~/.claude/settings.json` and will be used automatically on the next `claude` launch (or switch immediately in the current session via `/model`).
