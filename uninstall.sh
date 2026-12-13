#!/usr/bin/env bash
set -euo pipefail

SETTINGS_PATH="${FISH_SETTINGS_PATH:-$HOME/.claude/settings.json}"

if [ -f "$SETTINGS_PATH" ] && command -v python3 >/dev/null 2>&1; then
  cp "$SETTINGS_PATH" "${SETTINGS_PATH}.bak.uninstall.$(date +%Y%m%d%H%M%S)"
  FISH_SETTINGS="$SETTINGS_PATH" python3 -c '
import json, os, pathlib
sp = pathlib.Path(os.environ["FISH_SETTINGS"])
data = json.loads(sp.read_text(encoding="utf-8") or "{}")
env = data.get("env") if isinstance(data.get("env"), dict) else {}
for k in ["ANTHROPIC_BASE_URL", "ANTHROPIC_AUTH_TOKEN", "ANTHROPIC_API_KEY", "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"]:
    env.pop(k, None)
if env: data["env"] = env
else: data.pop("env", None)
data.pop("model", None)
data.pop("modelPicker", None)
sp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
'
fi

if command -v claude >/dev/null 2>&1; then
  claude plugin uninstall fish@fishai >/dev/null 2>&1 || true
  claude plugin marketplace remove fishai >/dev/null 2>&1 || true
fi

printf '✅ 已清除 Fish AI 中转站配置并卸载 fish@fishai 插件（原配置已备份）。\n'
