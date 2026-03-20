# ============================================================
# Claude Code Windows 离线安装包下载脚本
# 在【有网络访问权限的机器】上运行此脚本
# 运行完成后，将整个 ClaudeCode_Offline 文件夹拷贝到目标机器
# ============================================================

param(
    [string]$OutputDir = ".\ClaudeCode_Offline"
)

$ErrorActionPreference = "Stop"

# ---------- 颜色输出函数 ----------
function Write-Info  { param($msg) Write-Host "[INFO]  $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "[OK]    $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "[WARN]  $msg" -ForegroundColor Yellow }
function Write-Err   { param($msg) Write-Host "[ERROR] $msg" -ForegroundColor Red }

# ---------- 下载辅助函数 ----------
function Download-File {
    param(
        [string]$Url,
        [string]$Dest,
        [string]$Desc
    )
    Write-Info "正在下载: $Desc"
    Write-Info "  URL : $Url"
    Write-Info "  保存: $Dest"
    try {
        $ProgressPreference = 'SilentlyContinue'   # 关闭进度条，速度更快
        Invoke-WebRequest -Uri $Url -OutFile $Dest -UseBasicParsing
        $size = (Get-Item $Dest).Length / 1MB
        Write-Ok "  下载完成 ({0:N1} MB)" -f $size
    } catch {
        Write-Err "  下载失败: $_"
        throw
    }
}

# ============================================================
# 0. 创建输出目录
# ============================================================
Write-Host ""
Write-Host "========================================" -ForegroundColor Magenta
Write-Host "  Claude Code 离线资源下载工具" -ForegroundColor Magenta
Write-Host "========================================" -ForegroundColor Magenta
Write-Host ""

New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
New-Item -ItemType Directory -Force -Path "$OutputDir\git"  | Out-Null
New-Item -ItemType Directory -Force -Path "$OutputDir\claude" | Out-Null

# ============================================================
# 1. 检测当前系统架构
# ============================================================
$arch = if ([System.Environment]::Is64BitOperatingSystem) { "x64" } else { "x86" }
Write-Info "检测到系统架构: $arch"

# ============================================================
# 2. 获取 Git for Windows 最新版本号并下载
# ============================================================
Write-Host ""
Write-Host "--- [1/3] Git for Windows ---" -ForegroundColor Yellow

try {
    Write-Info "正在查询 Git for Windows 最新版本..."
    $ProgressPreference = 'SilentlyContinue'
    $gitRelease = Invoke-RestMethod -Uri "https://api.github.com/repos/git-for-windows/git/releases/latest" -UseBasicParsing
    $gitVersion = $gitRelease.tag_name   # 形如 v2.49.0.windows.1

    # 提取纯版本号，例如 2.49.0
    $gitVerClean = ($gitVersion -replace '^v', '') -replace '\.windows\.\d+$', ''
    $gitVerFull  = $gitVersion -replace '^v', ''   # 例如 2.49.0.windows.1

    # 拼装下载文件名，例如 Git-2.49.0-64-bit.exe
    if ($arch -eq "x64") {
        $gitFileName = "Git-$gitVerClean-64-bit.exe"
    } else {
        $gitFileName = "Git-$gitVerClean-32-bit.exe"
    }

    $gitUrl  = "https://github.com/git-for-windows/git/releases/download/$($gitRelease.tag_name)/$gitFileName"
    $gitDest = "$OutputDir\git\$gitFileName"
    Download-File -Url $gitUrl -Dest $gitDest -Desc "Git for Windows $gitVerClean ($arch)"

    # 保存版本信息
    @{ version = $gitVerClean; filename = $gitFileName } | ConvertTo-Json | Out-File "$OutputDir\git\git_info.json" -Encoding utf8
    Write-Ok "Git for Windows 已保存: $gitFileName"

} catch {
    Write-Warn "自动获取 Git 最新版本失败，将使用固定版本 2.49.0 重试..."
    # 回退到固定版本
    $gitFileName = if ($arch -eq "x64") { "Git-2.49.0-64-bit.exe" } else { "Git-2.49.0-32-bit.exe" }
    $gitUrl = "https://github.com/git-for-windows/git/releases/download/v2.49.0.windows.1/$gitFileName"
    $gitDest = "$OutputDir\git\$gitFileName"
    Download-File -Url $gitUrl -Dest $gitDest -Desc "Git for Windows 2.49.0 ($arch) [回退]"
    @{ version = "2.49.0"; filename = $gitFileName } | ConvertTo-Json | Out-File "$OutputDir\git\git_info.json" -Encoding utf8
}

# ============================================================
# 3. 下载 Claude Code install.ps1 安装脚本
# ============================================================
Write-Host ""
Write-Host "--- [2/3] Claude Code 安装脚本 ---" -ForegroundColor Yellow

$installScriptUrl  = "https://claude.ai/install.ps1"
$installScriptDest = "$OutputDir\claude\install.ps1"
Download-File -Url $installScriptUrl -Dest $installScriptDest -Desc "Claude Code install.ps1"

# ============================================================
# 4. 解析 install.ps1，找到二进制下载 URL 并预先缓存
# ============================================================
Write-Host ""
Write-Host "--- [3/3] Claude Code 二进制文件 ---" -ForegroundColor Yellow

try {
    $scriptContent = Get-Content $installScriptDest -Raw

    # 从脚本中提取版本号（通常形如 $VERSION = "2.x.x" 或 version = "2.x.x"）
    $versionMatch = [regex]::Match($scriptContent, '(?:VERSION|version)\s*=\s*["\x27]([0-9]+\.[0-9]+\.[0-9]+)["\x27]')
    if ($versionMatch.Success) {
        $claudeVersion = $versionMatch.Groups[1].Value
        Write-Info "从安装脚本解析到 Claude Code 版本: $claudeVersion"
    } else {
        # 回退：从 manifest 查询最新版本
        Write-Warn "未能从脚本解析版本，尝试从 manifest 获取..."
        $manifestBase = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases"
        # 先获取 install.ps1 里的实际下载 URL 模式
        $urlMatch = [regex]::Match($scriptContent, 'https://[^\s"'']+claude[^\s"'']+\.exe')
        if ($urlMatch.Success) {
            $binaryUrl = $urlMatch.Value
            Write-Info "从脚本提取到二进制 URL: $binaryUrl"
        } else {
            throw "无法从 install.ps1 中解析二进制下载地址"
        }
    }

    # 构造 Windows x64 二进制下载 URL（标准命名规则）
    if ($versionMatch.Success) {
        $claudeVersion = $versionMatch.Groups[1].Value
        # Claude Code Windows 二进制标准 URL 格式
        $binaryFileName = "claude-$claudeVersion-windows-x64.exe"
        $binaryUrl = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases/$claudeVersion/claude-windows-x64.exe"
    }

    # 尝试从脚本中直接提取实际 URL
    $urlPatterns = @(
        'https://[^\s"''<>]+windows[^\s"''<>]*\.exe',
        'https://[^\s"''<>]+claude[^\s"''<>]*\.exe'
    )
    $extractedUrl = $null
    foreach ($pattern in $urlPatterns) {
        $m = [regex]::Match($scriptContent, $pattern)
        if ($m.Success) {
            $extractedUrl = $m.Value
            Write-Info "从脚本中提取到 URL: $extractedUrl"
            break
        }
    }

    if ($extractedUrl) { $binaryUrl = $extractedUrl }

    $binaryDest = "$OutputDir\claude\claude-windows.exe"
    Download-File -Url $binaryUrl -Dest $binaryDest -Desc "Claude Code Windows 二进制"

    # 保存版本信息
    @{
        version     = if ($versionMatch.Success) { $versionMatch.Groups[1].Value } else { "unknown" }
        binary_url  = $binaryUrl
        binary_file = "claude-windows.exe"
    } | ConvertTo-Json | Out-File "$OutputDir\claude\claude_info.json" -Encoding utf8

} catch {
    Write-Warn "自动解析二进制 URL 失败: $_"
    Write-Warn "install.ps1 已下载，离线安装时脚本将尝试直接运行"
    Write-Warn "如果目标机器也无法访问 claude.ai，请手动访问以下地址下载二进制："
    Write-Warn "  https://storage.googleapis.com/claude-code-dist-.../claude-code-releases/latest/claude-windows-x64.exe"
    Write-Warn "保存为 $OutputDir\claude\claude-windows.exe"
    # 标记需要手动下载
    @{ manual_download_required = $true; binary_file = "claude-windows.exe" } |
        ConvertTo-Json | Out-File "$OutputDir\claude\claude_info.json" -Encoding utf8
}

# ============================================================
# 5. 生成文件清单
# ============================================================
Write-Host ""
Write-Host "--- 生成文件清单 ---" -ForegroundColor Yellow

$manifest = @()
Get-ChildItem -Recurse -File $OutputDir | ForEach-Object {
    $hash = (Get-FileHash $_.FullName -Algorithm SHA256).Hash
    $manifest += [PSCustomObject]@{
        file   = $_.FullName.Replace("$OutputDir\", "")
        size   = $_.Length
        sha256 = $hash
    }
}
$manifest | ConvertTo-Json | Out-File "$OutputDir\MANIFEST.json" -Encoding utf8

# ============================================================
# 6. 完成提示
# ============================================================
Write-Host ""
Write-Host "========================================" -ForegroundColor Green
Write-Host "  下载完成！" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host ""
Write-Host "输出目录: $(Resolve-Path $OutputDir)" -ForegroundColor White
Write-Host ""
Write-Host "目录结构:" -ForegroundColor White
Get-ChildItem -Recurse $OutputDir | Where-Object { !$_.PSIsContainer } | ForEach-Object {
    $rel  = $_.FullName.Replace("$(Resolve-Path $OutputDir)\", "")
    $size = "{0:N1} MB" -f ($_.Length / 1MB)
    Write-Host "  $rel  ($size)" -ForegroundColor Gray
}
Write-Host ""
Write-Host "下一步: 将 ClaudeCode_Offline 文件夹复制到目标 Windows 机器," -ForegroundColor Yellow
Write-Host "        然后运行 2_install_offline.ps1 完成安装。" -ForegroundColor Yellow
Write-Host ""
