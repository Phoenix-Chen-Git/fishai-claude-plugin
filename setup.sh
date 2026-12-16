#!/usr/bin/env bash
set -euo pipefail

# Fish AI one-time setup for Claude Code (macOS / Linux)
# Configures ~/.claude/settings.json permanently for fishapi.kdns.fr (default: gpt-6.3-astra)
# and installs the third-party `fish@fishai` Claude Code plugin.

BASE_URL="${FISH_BASE_URL:-https://fishapi.kdns.fr}"
TARGET_MODEL="${FISH_MODEL:-gpt-6.3-astra}"
TOKEN="${FISH_API_KEY:-}"
SETTINGS_PATH="${FISH_SETTINGS_PATH:-$HOME/.claude/settings.json}"
MARKETPLACE_REPO="${FISH_MARKETPLACE_REPO:-Phoenix-Chen-Git/fishai-claude-plugin}"
INSTALL_PLUGIN=1

while [ $# -gt 0 ]; do
  case "$1" in
    --key) TOKEN="${2:-}"; shift 2 ;;
    --model) TARGET_MODEL="${2:-}"; shift 2 ;;
    --base-url) BASE_URL="${2:-}"; shift 2 ;;
    --settings-path) SETTINGS_PATH="${2:-}"; shift 2 ;;
    --no-plugin) INSTALL_PLUGIN=0; shift ;;
    -h|--help)
      cat <<'EOF'
Usage: setup.sh [--key relay-xxx] [--model gpt-6.3-astra] [--base-url https://fishapi.kdns.fr] [--no-plugin]
EOF
      exit 0 ;;
    *) printf '未知参数: %s\n' "$1" >&2; exit 1 ;;
  esac
done

BASE_URL="${BASE_URL%/}"

command -v curl >/dev/null 2>&1 || { printf '请先安装 curl。\n' >&2; exit 1; }
if [ "$INSTALL_PLUGIN" = "1" ] && ! command -v claude >/dev/null 2>&1; then
  printf '未检测到 Claude Code CLI，请先安装：npm install -g @anthropic-ai/claude-code\n' >&2
  exit 1
fi

if [ -z "$TOKEN" ]; then
  if [ -r /dev/tty ]; then
    printf '粘贴你的 Fish AI 中转 key（relay-...，输入不回显），然后按回车：' >/dev/tty
    IFS= read -rs TOKEN </dev/tty || exit 1
    printf '\n' >/dev/tty
  else
    printf '请通过 --key relay-xxx 或环境变量 FISH_API_KEY 提供中转 key。\n' >&2
    exit 1
  fi
fi

case "$TOKEN" in
  relay-?*) ;;
  *) printf 'Key 格式不正确：请输入 relay- 开头的中转 key。\n' >&2; exit 1 ;;
esac

printf '正在连接 %s 拉取可用模型列表...\n' "$BASE_URL"
CATALOG=$(printf 'Authorization: Bearer %s\n' "$TOKEN" |
  curl -fsS --max-time 20 -H @- "$BASE_URL/v1/models") || {
  printf '模型列表读取失败，请检查 key 是否有效或网络连接。\n' >&2
  exit 1
}

mkdir -p "$(dirname "$SETTINGS_PATH")"
if [ -f "$SETTINGS_PATH" ]; then
  cp "$SETTINGS_PATH" "${SETTINGS_PATH}.bak.$(date +%Y%m%d%H%M%S)"
fi

if command -v python3 >/dev/null 2>&1; then
  SUMMARY=$(printf '%s' "$CATALOG" | \
    FISH_BASE_URL="$BASE_URL" FISH_TOKEN="$TOKEN" FISH_TARGET="$TARGET_MODEL" FISH_SETTINGS="$SETTINGS_PATH" \
    python3 -c '
import json, os, pathlib, sys

base_url = os.environ["FISH_BASE_URL"]
token = os.environ["FISH_TOKEN"]
target = os.environ["FISH_TARGET"]
sp = pathlib.Path(os.environ["FISH_SETTINGS"])

catalog = json.load(sys.stdin)
items = [m for m in catalog.get("data", []) if isinstance(m, dict) and m.get("id")]
if not items:
    sys.exit("这枚 key 当前没有可用模型。")

priority = [target, "gpt-6.3-astra", "gpt-6.2-sol", "swe-2-1", "minimax-m4", "premium-gemini-4-argon", "premium-claude-sonnet-5-5", "premium-claude-opus-5-5"]
items.sort(key=lambda m: (priority.index(m["id"]) if m["id"] in priority else 999, m["id"]))
ids = [m["id"] for m in items]
default_model = target if target in ids else ids[0]
def pick_alias(cands):
    return next((c for c in cands if c in ids), default_model)
options = []
for m in items:
    disc = (m.get("billing") or {}).get("discount_label")
    row = {"model": m["id"], "label": m.get("display_name") or m["id"]}
    if disc:
        row["description"] = f"Fish AI · {disc}"
    options.append(row)

data = {}
if sp.exists():
    try:
        data = json.loads(sp.read_text(encoding="utf-8") or "{}")
    except Exception:
        data = {}
if not isinstance(data, dict):
    data = {}

env = data.get("env") if isinstance(data.get("env"), dict) else {}
env["ANTHROPIC_BASE_URL"] = base_url
env["ANTHROPIC_AUTH_TOKEN"] = token
env["ANTHROPIC_API_KEY"] = ""
env["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] = "1"
# Clear ANTHROPIC_MODEL so /model can freely switch models in-session!
for k in ["ANTHROPIC_MODEL", "ANTHROPIC_DEFAULT_MODEL", "ANTHROPIC_DEFAULT_FABLE_MODEL"]:
    env.pop(k, None)
# Map built-in aliases so row #1 (Default) and older Claude Code versions also route to valid Fish AI models
env["ANTHROPIC_DEFAULT_OPUS_MODEL"] = default_model
env["ANTHROPIC_DEFAULT_SONNET_MODEL"] = pick_alias(["gpt-6.2-sol", "premium-claude-sonnet-5-5", default_model])
env["ANTHROPIC_DEFAULT_HAIKU_MODEL"] = pick_alias(["swe-2-1", "minimax-m4", default_model])
data["env"] = env
data["model"] = default_model
data["modelPicker"] = {"replaceBuiltInOptions": True, "options": options}

perms = data.get("permissions") if isinstance(data.get("permissions"), dict) else {}
deny = perms.get("deny") if isinstance(perms.get("deny"), list) else []
if "ScheduleWakeup" not in deny:
    deny.append("ScheduleWakeup")
perms["deny"] = deny
data["permissions"] = perms

sp.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
try:
    os.chmod(sp, 0o600)
except OSError:
    pass
print(f"{default_model}|{len(options)}")
')
elif command -v node >/dev/null 2>&1; then
  SUMMARY=$(printf '%s' "$CATALOG" | \
    FISH_BASE_URL="$BASE_URL" FISH_TOKEN="$TOKEN" FISH_TARGET="$TARGET_MODEL" FISH_SETTINGS="$SETTINGS_PATH" \
    node -e '
const fs = require("fs");
const baseUrl = process.env.FISH_BASE_URL;
const token = process.env.FISH_TOKEN;
const target = process.env.FISH_TARGET;
const sp = process.env.FISH_SETTINGS;

const catalog = JSON.parse(fs.readFileSync(0, "utf8"));
let items = (catalog.data || []).filter(m => m && typeof m === "object" && m.id);
if (!items.length) { console.error("这枚 key 当前没有可用模型。"); process.exit(1); }
const prio = [target, "gpt-6.3-astra", "gpt-6.2-sol", "swe-2-1", "minimax-m4", "premium-gemini-4-argon", "premium-claude-sonnet-5-5", "premium-claude-opus-5-5"];
items.sort((a, b) => {
  const pa = prio.indexOf(a.id), pb = prio.indexOf(b.id);
  return (pa === -1 ? 999 : pa) - (pb === -1 ? 999 : pb) || a.id.localeCompare(b.id);
});
const ids = items.map(m => m.id);
const defaultModel = ids.includes(target) ? target : ids[0];
const pickAlias = (cands) => cands.find(c => ids.includes(c)) || defaultModel;
const options = items.map(m => {
  const row = { model: m.id, label: m.display_name || m.id };
  if (m.billing && m.billing.discount_label) row.description = `Fish AI · ${m.billing.discount_label}`;
  return row;
});

let data = {};
if (fs.existsSync(sp)) {
  try { data = JSON.parse(fs.readFileSync(sp, "utf8") || "{}"); } catch {}
}
if (!data || typeof data !== "object") data = {};
const env = (data.env && typeof data.env === "object") ? data.env : {};
env.ANTHROPIC_BASE_URL = baseUrl;
env.ANTHROPIC_AUTH_TOKEN = token;
env.ANTHROPIC_API_KEY = "";
env.CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC = "1";
for (const k of ["ANTHROPIC_MODEL", "ANTHROPIC_DEFAULT_MODEL", "ANTHROPIC_DEFAULT_FABLE_MODEL"]) delete env[k];
env.ANTHROPIC_DEFAULT_OPUS_MODEL = defaultModel;
env.ANTHROPIC_DEFAULT_SONNET_MODEL = pickAlias(["gpt-6.2-sol", "premium-claude-sonnet-5-5", defaultModel]);
env.ANTHROPIC_DEFAULT_HAIKU_MODEL = pickAlias(["swe-2-1", "minimax-m4", defaultModel]);
data.env = env;
data.model = defaultModel;
data.modelPicker = { replaceBuiltInOptions: true, options };
const perms = (data.permissions && typeof data.permissions === "object") ? data.permissions : {};
const deny = Array.isArray(perms.deny) ? perms.deny : [];
if (!deny.includes("ScheduleWakeup")) deny.push("ScheduleWakeup");
perms.deny = deny;
data.permissions = perms;

fs.writeFileSync(sp, JSON.stringify(data, null, 2) + "\n", { mode: 0o600 });
try { fs.chmodSync(sp, 0o600); } catch {}
console.log(`${defaultModel}|${options.length}`);
')
else
  printf '需要 python3 或 node 来写入配置文件。\n' >&2
  exit 1
fi

CHOSEN_MODEL="${SUMMARY%%|*}"
MODEL_COUNT="${SUMMARY##*|}"

PLUGIN_STATUS="已跳过 (--no-plugin)"
if [ "$INSTALL_PLUGIN" = "1" ]; then
  printf '正在安装 Fish AI Claude Code 插件 (fish@fishai)...\n'
  if claude plugin marketplace add "$MARKETPLACE_REPO" >/dev/null 2>&1 || claude plugin marketplace update fishai >/dev/null 2>&1; then
    if claude plugin install fish@fishai >/dev/null 2>&1 || claude plugin update fish@fishai >/dev/null 2>&1; then
      PLUGIN_STATUS="已安装 fish@fishai"
    else
      PLUGIN_STATUS="市场已添加（可在 claude 中执行 /plugin install fish@fishai）"
    fi
  else
    PLUGIN_STATUS="插件拉取失败（不影响使用，可稍后运行 claude plugin marketplace add $MARKETPLACE_REPO）"
  fi
fi

cat <<EOF

✅ Fish AI Claude Code 配置完成！
  - 中转站地址：${BASE_URL}
  - 默认模型：  ${CHOSEN_MODEL}（已同步 ${MODEL_COUNT} 个可用模型到 /model）
  - 配置文件：  ${SETTINGS_PATH}（权限已设为仅当前用户可读）
  - 配套插件：  ${PLUGIN_STATUS}

以后直接运行即可，无需再粘贴脚本或重输 key：
  claude
（或免审批模式：claude --dangerously-skip-permissions）

切换模型（实时生效，无需重启）：
  对话中输入 /model           弹出全站 ${MODEL_COUNT} 个模型选择器（↑↓ 选择，Enter 保存默认，s 仅本次生效）
  对话中输入 /model swe-2-1   一键直切免费模型（也支持任意模型名）

插件内置命令：
  /fish:refresh   刷新最新模型列表
  /fish:balance   查看余额与 7 天用量
  /fish:news      查看中转站最新公告与折扣
  /fish:model     永久切换默认模型
EOF
