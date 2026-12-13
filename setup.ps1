# Fish AI one-time setup for Claude Code (Windows PowerShell)
# Usage: irm https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/setup.ps1 | iex
param(
    [string]$Key = $env:FISH_API_KEY,
    [string]$Model = $(if ($env:FISH_MODEL) { $env:FISH_MODEL } else { "gpt-6.3-astra" }),
    [string]$BaseUrl = $(if ($env:FISH_BASE_URL) { $env:FISH_BASE_URL } else { "https://fishapi.kdns.fr" }),
    [string]$SettingsPath = $(if ($env:FISH_SETTINGS_PATH) { $env:FISH_SETTINGS_PATH } else { Join-Path $HOME ".claude\settings.json" }),
    [string]$MarketplaceRepo = "Phoenix-Chen-Git/fishai-claude-plugin",
    [switch]$NoPlugin
)

$ErrorActionPreference = "Stop"
$BaseUrl = $BaseUrl.TrimEnd("/")

if (-not $NoPlugin -and -not (Get-Command claude -ErrorAction SilentlyContinue)) {
    Write-Error "未检测到 Claude Code CLI，请先安装：npm install -g @anthropic-ai/claude-code"
    exit 1
}

if (-not $Key) {
    $sec = Read-Host "粘贴你的 Fish AI 中转 key (relay-...，输入不回显)" -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($sec)
    try { $Key = [Runtime.InteropServices.Marshal]::PtrToStringAuto($bstr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}
$Key = "$Key".Trim()
if ($Key -notmatch "^relay-.+") {
    Write-Error "Key 格式不正确：请输入 relay- 开头的中转 key。"
    exit 1
}

Write-Host "正在连接 $BaseUrl 拉取可用模型列表..."
$catalog = Invoke-RestMethod -Uri "$BaseUrl/v1/models" -Headers @{ Authorization = "Bearer $Key"; Accept = "application/json" } -TimeoutSec 20
$items = @($catalog.data | Where-Object { $_ -and $_.id })
if ($items.Count -eq 0) {
    Write-Error "这枚 key 当前没有可用模型。"
    exit 1
}

$preferred = $items | Where-Object { $_.id -eq $Model } | Select-Object -First 1
$rest = $items | Where-Object { $_.id -ne $Model }
$ordered = if ($preferred) { @($preferred) + @($rest) } else { $items }
$defaultModel = $ordered[0].id
$options = @($ordered | ForEach-Object { @{ model = $_.id; label = $(if ($_.display_name) { $_.display_name } else { $_.id }) } })

$dir = Split-Path -Parent $SettingsPath
New-Item -ItemType Directory -Force -Path $dir | Out-Null
if (Test-Path $SettingsPath) {
    Copy-Item $SettingsPath "$SettingsPath.bak.$(Get-Date -Format 'yyyyMMddHHmmss')" -Force
}

$data = @{}
if (Test-Path $SettingsPath) {
    try {
        $raw = Get-Content $SettingsPath -Raw -Encoding UTF8
        if ($raw.Trim()) { $data = $raw | ConvertFrom-Json -AsHashtable }
    } catch { $data = @{} }
}
if (-not ($data -is [hashtable])) { $data = @{} }

$envMap = if ($data.ContainsKey("env") -and $data["env"] -is [hashtable]) { $data["env"] } else { @{} }
$envMap["ANTHROPIC_BASE_URL"] = $BaseUrl
$envMap["ANTHROPIC_AUTH_TOKEN"] = $Key
$envMap["ANTHROPIC_API_KEY"] = ""
$envMap["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] = "1"
foreach ($k in @("ANTHROPIC_MODEL","ANTHROPIC_DEFAULT_MODEL","ANTHROPIC_DEFAULT_HAIKU_MODEL","ANTHROPIC_DEFAULT_SONNET_MODEL","ANTHROPIC_DEFAULT_OPUS_MODEL","ANTHROPIC_DEFAULT_FABLE_MODEL")) {
    $envMap.Remove($k) | Out-Null
}
$data["env"] = $envMap
$data["model"] = $defaultModel
$data["modelPicker"] = @{ replaceBuiltInOptions = $true; options = $options }

$perms = if ($data.ContainsKey("permissions") -and $data["permissions"] -is [hashtable]) { $data["permissions"] } else { @{} }
$deny = if ($perms.ContainsKey("deny") -and $perms["deny"]) { [System.Collections.ArrayList]@($perms["deny"]) } else { [System.Collections.ArrayList]@() }
if (-not $deny.Contains("ScheduleWakeup")) { [void]$deny.Add("ScheduleWakeup") }
$perms["deny"] = @($deny)
$data["permissions"] = $perms

$json = $data | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText($SettingsPath, $json + "`n", (New-Object System.Text.UTF8Encoding($false)))

$pluginStatus = "已跳过 (-NoPlugin)"
if (-not $NoPlugin) {
    Write-Host "正在安装 Fish AI Claude Code 插件 (fish@fishai)..."
    try {
        & claude plugin marketplace add $MarketplaceRepo 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) { & claude plugin marketplace update fishai 2>$null | Out-Null }
        & claude plugin install "fish@fishai" 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0) { & claude plugin update "fish@fishai" 2>$null | Out-Null }
        $pluginStatus = "已安装 fish@fishai"
    } catch {
        $pluginStatus = "插件拉取失败（不影响使用，可稍后运行 claude plugin marketplace add $MarketplaceRepo）"
    }
}

Write-Host ""
Write-Host "Fish AI Claude Code 配置完成！" -ForegroundColor Green
Write-Host "  - 中转站地址：$BaseUrl"
Write-Host "  - 默认模型：  $defaultModel（已同步 $($options.Count) 个可用模型到 /model）"
Write-Host "  - 配置文件：  $SettingsPath"
Write-Host "  - 配套插件：  $pluginStatus"
Write-Host ""
Write-Host "以后直接运行 claude 即可使用（免审批模式：claude --dangerously-skip-permissions）"
Write-Host "插件命令：/fish:refresh · /fish:balance · /fish:news · /fish:model"
