# Fish AI Plugin & One-Line Setup for Claude Code

一行命令为 **Claude Code** 永久配置 Fish AI 中转站（`https://fishapi.kdns.fr`）、默认启用 **`gpt-6.3-astra`**、同步完整 `/model` 列表，并自动安装第三方插件 **`fish@fishai`**。

以后只需在终端直接输入 `claude` 即可开箱即用，**再也不用每次粘贴启动脚本或重新输入 Key**。

---

## 一键配置（仅需执行一次）

### macOS / Linux
```bash
curl -fsSL https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/setup.sh | bash
```
国内加速镜像：
```bash
curl -fsSL https://github.ihnic.com/https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/setup.sh | bash
```

### Windows (PowerShell)
```powershell
irm https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/setup.ps1 | iex
```
国内加速镜像：
```powershell
irm https://github.ihnic.com/https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/setup.ps1 | iex
```

> 运行后会提示粘贴你的 `relay-...` 中转 Key（输入不回显），自动安全合并进 `~/.claude/settings.json`（自动备份原配置且 `chmod 600` 仅当前用户可读），并自动安装 `fish@fishai` 插件。

---

## 日常使用

配置完成后，以后直接敲：
```bash
claude
# 或免确认模式：
claude --dangerously-skip-permissions
```

### 配套插件斜杠命令（`fish@fishai`）
| 命令 | 功能 |
|---|---|
| `/fish:refresh` | 一键重新拉取中转站最新模型列表并更新 `/model` 选择器 |
| `/fish:balance` | 查询当前账户余额、额度与最近 7 天用量明细 |
| `/fish:news` | 查看中转站最新公告与折扣活动 |
| `/fish:model <模型ID>` | 永久切换默认模型（如 `/fish:model gpt-6.3-astra`） |

### 仅安装 / 更新插件（已手动配好环境时）
```bash
claude plugin marketplace add Phoenix-Chen-Git/fishai-claude-plugin
claude plugin install fish@fishai
```

### 恢复 / 卸载
```bash
curl -fsSL https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/uninstall.sh | bash
```
