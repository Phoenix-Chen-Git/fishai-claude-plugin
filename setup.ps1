# Fish AI one-time setup for Claude Code (Windows PowerShell 5.1 & 7+ compatible)
# Usage: irm https://github.ihnic.com/https://raw.githubusercontent.com/Phoenix-Chen-Git/fishai-claude-plugin/main/setup.ps1 | iex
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

function ConvertTo-DeepHashtable($obj) {
    if ($null -eq $obj) { return $null }
    if ($obj -is [System.Collections.IDictionary]) {
        $ht = @{}
        foreach ($k in $obj.Keys) { $ht[$k] = ConvertTo-DeepHashtable $obj[$k] }
        return $ht
    }
    if ($obj -is [System.Management.Automation.PSCustomObject]) {
        $ht = @{}
        foreach ($p in $obj.PSObject.Properties) { $ht[$p.Name] = ConvertTo-DeepHashtable $p.Value }
        return $ht
    }
    if ($obj -is [System.Collections.IEnumerable] -and -not ($obj -is [string])) {
        $arr = @()
        foreach ($item in $obj) { $arr += ,(ConvertTo-DeepHashtable $item) }
        return $arr
    }
    return $obj
}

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

$priority = @($Model, "gpt-6.3-astra", "gpt-6.2-sol", "swe-2-1", "minimax-m4", "premium-gemini-4-argon", "premium-claude-sonnet-5-5", "premium-claude-opus-5-5")
$ordered = @($items | Sort-Object @{ Expression = { $idx = [Array]::IndexOf($priority, $_.id); if ($idx -ge 0) { $idx } else { 999 } } }, @{ Expression = { $_.id } })
$ids = @($ordered | ForEach-Object { $_.id })
$defaultModel = if ($ids -contains $Model) { $Model } else { $ids[0] }
$pickAlias = {
    param([string[]]$cands)
    foreach ($c in $cands) { if ($ids -contains $c) { return $c } }
    return $defaultModel
}

$options = @($ordered | ForEach-Object {
    $row = @{ model = $_.id; label = $(if ($_.display_name) { $_.display_name } else { $_.id }) }
    if ($_.billing -and $_.billing.discount_label) { $row["description"] = "Fish AI · $($_.billing.discount_label)" }
    $row
})

$dir = Split-Path -Parent $SettingsPath
New-Item -ItemType Directory -Force -Path $dir | Out-Null
if (Test-Path $SettingsPath) {
    Copy-Item $SettingsPath "$SettingsPath.bak.$(Get-Date -Format 'yyyyMMddHHmmss')" -Force
}

$data = @{}
if (Test-Path $SettingsPath) {
    try {
        $raw = Get-Content $SettingsPath -Raw -Encoding UTF8
        if ($raw.Trim()) { $data = ConvertTo-DeepHashtable ($raw | ConvertFrom-Json) }
    } catch { $data = @{} }
}
if (-not ($data -is [hashtable])) { $data = @{} }

$envMap = if ($data.ContainsKey("env") -and $data["env"] -is [hashtable]) { $data["env"] } else { @{} }
$envMap["ANTHROPIC_BASE_URL"] = $BaseUrl
$envMap["ANTHROPIC_AUTH_TOKEN"] = $Key
$envMap["ANTHROPIC_API_KEY"] = ""
$envMap["CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC"] = "1"
foreach ($k in @("ANTHROPIC_MODEL","ANTHROPIC_DEFAULT_MODEL","ANTHROPIC_DEFAULT_FABLE_MODEL")) {
    $envMap.Remove($k) | Out-Null
}
$envMap["ANTHROPIC_DEFAULT_OPUS_MODEL"] = $defaultModel
$envMap["ANTHROPIC_DEFAULT_SONNET_MODEL"] = (& $pickAlias @("gpt-6.2-sol", "premium-claude-sonnet-5-5", $defaultModel))
$envMap["ANTHROPIC_DEFAULT_HAIKU_MODEL"] = (& $pickAlias @("swe-2-1", "minimax-m4", $defaultModel))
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
Write-Host "切换模型（实时生效）：对话中输入 /model 选模型，或 /model swe-2-1 直切"
Write-Host "插件命令：/fish:refresh · /fish:balance · /fish:news · /fish:model"
