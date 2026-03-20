# ============================================================
# Claude Code Windows 离线安装脚本
# 在【目标 Windows 机器】上运行此脚本
# 请确保本脚本与 ClaudeCode_Offline 文件夹位于同一目录
# ============================================================

param(
    [string]$ResourceDir = ".\ClaudeCode_Offline",
    [switch]$SkipGit,        # 跳过 Git 安装（已安装 Git 时使用）
    [switch]$Force           # 强制重新安装（覆盖已有版本）
)

$ErrorActionPreference = "Stop"

# ======================== 颜色输出函数 ========================
function Write-Info  { param($msg) Write-Host "[INFO]  $msg" -ForegroundColor Cyan }
function Write-Ok    { param($msg) Write-Host "[OK]    $msg" -ForegroundColor Green }
function Write-Warn  { param($msg) Write-Host "[WARN]  $msg" -ForegroundColor Yellow }
function Write-Err   { param($msg) Write-Host "[ERROR] $msg" -ForegroundColor Red }
function Write-Step  { param($msg) Write-Host "`n>>> $msg" -ForegroundColor Magenta }

# ======================== 权限检查 ========================
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Write-Warn "当前非管理员身份运行。Git 安装需要管理员权限。"
    Write-Warn "建议：右键 PowerShell → 以管理员身份运行"
    Write-Warn "Claude Code 本体安装不需要管理员权限，将继续..."
}

# ======================== Banner ========================
Write-Host ""
Write-Host "========================================" -ForegroundColor Magenta
Write-Host "  Claude Code 离线安装工具" -ForegroundColor Magenta
Write-Host "========================================" -ForegroundColor Magenta
Write-Host ""

# ======================== 1. 检查资源目录 ========================
Write-Step "Step 1: 检查离线资源包"

if (-not (Test-Path $ResourceDir)) {
    Write-Err "未找到资源目录: $ResourceDir"
    Write-Err "请确保 ClaudeCode_Offline 文件夹与本脚本在同一目录"
    exit 1
}

$gitDir    = "$ResourceDir\git"
$claudeDir = "$ResourceDir\claude"

# 读取 Git 信息
$gitInfo = $null
if (Test-Path "$gitDir\git_info.json") {
    $gitInfo = Get-Content "$gitDir\git_info.json" -Raw | ConvertFrom-Json
    Write-Info "Git 安装包版本: $($gitInfo.version)"
} else {
    Write-Warn "未找到 git_info.json，将尝试自动搜索安装包"
}

# 读取 Claude 信息
$claudeInfo = $null
if (Test-Path "$claudeDir\claude_info.json") {
    $claudeInfo = Get-Content "$claudeDir\claude_info.json" -Raw | ConvertFrom-Json
    Write-Info "Claude Code 版本: $($claudeInfo.version)"
}

# ======================== 2. 安装 Git for Windows ========================
Write-Step "Step 2: 安装 Git for Windows"

if ($SkipGit) {
    Write-Info "已指定 -SkipGit 参数，跳过 Git 安装"
} else {
    # 检查 Git 是否已安装
    $gitInstalled = $false
    try {
        $gitVer = & git --version 2>$null
        if ($LASTEXITCODE -eq 0) {
            Write-Ok "Git 已安装: $gitVer"
            $gitInstalled = $true
        }
    } catch {}

    if ($gitInstalled -and -not $Force) {
        Write-Info "Git 已存在，跳过安装（使用 -Force 可强制重新安装）"
    } else {
        # 找到安装包
        $gitExe = $null
        if ($gitInfo -and $gitInfo.filename) {
            $gitExe = "$gitDir\$($gitInfo.filename)"
        }
        if (-not $gitExe -or -not (Test-Path $gitExe)) {
            # 自动搜索
            $gitExe = Get-ChildItem "$gitDir\*.exe" -ErrorAction SilentlyContinue |
                      Where-Object { $_.Name -match "Git-" } |
                      Select-Object -First 1 -ExpandProperty FullName
        }

        if (-not $gitExe) {
            Write-Err "未在 $gitDir 找到 Git 安装包"
            Write-Err "请将 Git-*-64-bit.exe 放入 $gitDir 目录"
            exit 1
        }

        Write-Info "使用安装包: $(Split-Path $gitExe -Leaf)"

        if (-not $isAdmin) {
            Write-Warn "缺少管理员权限，尝试静默安装（可能失败）"
        }

        Write-Info "正在静默安装 Git，请稍候..."
        # /VERYSILENT 静默安装
        # /NORESTART  安装完不重启
        # /COMPONENTS 选择组件，确保包含 gitbash 和 cmd 集成
        $gitArgs = @(
            "/VERYSILENT",
            "/NORESTART",
            "/NOCANCEL",
            "/SP-",
            '/COMPONENTS="icons,ext\reg\shellhere,assoc,assoc_sh,gitlfs,consolefont,scalar"',
            '/TASKS="addpath,consolefont"'
        )
        $proc = Start-Process -FilePath $gitExe -ArgumentList $gitArgs -Wait -PassThru
        if ($proc.ExitCode -eq 0) {
            Write-Ok "Git 安装成功！"
        } else {
            Write-Err "Git 安装失败，退出码: $($proc.ExitCode)"
            Write-Warn "请尝试手动双击安装包: $gitExe"
        }

        # 刷新当前会话的 PATH
        $env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" +
                    [System.Environment]::GetEnvironmentVariable("Path","User")
    }
}

# 验证 Git
try {
    $gitVer = & git --version 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "Git 验证通过: $gitVer"
    } else {
        throw "git command failed"
    }
} catch {
    Write-Warn "当前会话中 Git 不可用。"
    Write-Warn "可能需要重新打开 PowerShell 后 PATH 才会生效。"
    Write-Warn "请重启 PowerShell 并再次运行本脚本（加 -SkipGit 参数）"
}

# 检查 Git Bash 路径
$gitBashPaths = @(
    "C:\Program Files\Git\bin\bash.exe",
    "C:\Program Files (x86)\Git\bin\bash.exe",
    "$env:LOCALAPPDATA\Programs\Git\bin\bash.exe"
)
$gitBashExe = $gitBashPaths | Where-Object { Test-Path $_ } | Select-Object -First 1

if ($gitBashExe) {
    Write-Ok "找到 Git Bash: $gitBashExe"
} else {
    Write-Warn "未找到 Git Bash（安装完成后可能需要重启 PowerShell）"
}

# ======================== 3. 安装 Claude Code ========================
Write-Step "Step 3: 安装 Claude Code"

# 检查是否已安装
$claudeInstalled = $false
try {
    $claudeVer = & claude --version 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "Claude Code 已安装: $claudeVer"
        $claudeInstalled = $true
    }
} catch {}

if ($claudeInstalled -and -not $Force) {
    Write-Info "Claude Code 已存在，跳过安装（使用 -Force 可强制重新安装）"
} else {
    # 目标安装路径（与官方 install.ps1 一致）
    $claudeInstallDir = "$env:USERPROFILE\.local\bin"
    $claudeExeDest    = "$claudeInstallDir\claude.exe"
    New-Item -ItemType Directory -Force -Path $claudeInstallDir | Out-Null

    # ---------- 方式 A：使用预下载的二进制 ----------
    $binaryFile = "$claudeDir\claude-windows.exe"
    if (-not (Test-Path $binaryFile) -and $claudeInfo -and $claudeInfo.binary_file) {
        $binaryFile = "$claudeDir\$($claudeInfo.binary_file)"
    }

    if (Test-Path $binaryFile) {
        Write-Info "找到预下载的 Claude Code 二进制文件"
        Write-Info "正在复制到: $claudeExeDest"
        Copy-Item -Path $binaryFile -Destination $claudeExeDest -Force
        Write-Ok "Claude Code 二进制已复制"

        # 为了兼容官方 install.ps1 的元数据，创建 version 文件
        $versionStr = if ($claudeInfo -and $claudeInfo.version -ne "unknown") {
            $claudeInfo.version
        } else { "unknown" }
        $metaDir = "$env:USERPROFILE\.local\share\claude"
        New-Item -ItemType Directory -Force -Path $metaDir | Out-Null
        @{ version = $versionStr; installMethod = "offline-binary" } |
            ConvertTo-Json | Out-File "$metaDir\install_info.json" -Encoding utf8

    # ---------- 方式 B：运行 install.ps1（需要访问 claude.ai） ----------
    } elseif (Test-Path "$claudeDir\install.ps1") {
        Write-Warn "未找到预下载二进制，尝试运行 install.ps1（需要网络访问 claude.ai）"
        Write-Info "如果目标机器无法访问 claude.ai，此步骤将失败"
        $choice = Read-Host "是否继续运行 install.ps1？[y/N]"
        if ($choice -match "^[yY]$") {
            try {
                Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser -Force
                & PowerShell -ExecutionPolicy Bypass -File "$claudeDir\install.ps1"
            } catch {
                Write-Err "install.ps1 执行失败: $_"
            }
        } else {
            Write-Warn "跳过 Claude Code 安装"
        }
    } else {
        Write-Err "未找到 Claude Code 安装包或安装脚本"
        Write-Err "请重新运行下载脚本 1_download_resources.ps1"
        exit 1
    }
}

# ======================== 4. 配置 PATH 环境变量 ========================
Write-Step "Step 4: 配置 PATH 环境变量"

$claudeBinDir = "$env:USERPROFILE\.local\bin"

# 读取当前用户 PATH
$currentUserPath = [System.Environment]::GetEnvironmentVariable("Path", "User")
if ($currentUserPath -notlike "*$claudeBinDir*") {
    Write-Info "将 $claudeBinDir 添加到用户 PATH"
    $newPath = if ($currentUserPath) { "$currentUserPath;$claudeBinDir" } else { $claudeBinDir }
    [System.Environment]::SetEnvironmentVariable("Path", $newPath, "User")
    Write-Ok "PATH 已更新（重新打开终端后生效）"
} else {
    Write-Ok "PATH 已包含 $claudeBinDir"
}

# 立即刷新当前会话 PATH
$env:Path = [System.Environment]::GetEnvironmentVariable("Path","Machine") + ";" +
            [System.Environment]::GetEnvironmentVariable("Path","User")

# ======================== 5. 如果 Git Bash 路径不在设置中，自动配置 ========================
Write-Step "Step 5: 配置 Git Bash 路径（可选）"

if ($gitBashExe) {
    $settingsDir = "$env:USERPROFILE\.claude"
    $settingsFile = "$settingsDir\settings.json"
    New-Item -ItemType Directory -Force -Path $settingsDir | Out-Null

    $settings = @{}
    if (Test-Path $settingsFile) {
        try { $settings = Get-Content $settingsFile -Raw | ConvertFrom-Json -AsHashtable }
        catch { $settings = @{} }
    }

    if (-not $settings.ContainsKey("gitBashPath") -or $Force) {
        $settings["gitBashPath"] = $gitBashExe.Replace("\", "/")
        $settings | ConvertTo-Json -Depth 5 | Out-File $settingsFile -Encoding utf8
        Write-Ok "已配置 Git Bash 路径: $gitBashExe"
    } else {
        Write-Info "Git Bash 路径已在 settings.json 中配置"
    }
} else {
    Write-Warn "Git Bash 未找到，跳过自动配置"
    Write-Warn "如果 claude 运行时报 Git Bash 相关错误，请手动在以下文件中添加配置："
    Write-Warn "  $env:USERPROFILE\.claude\settings.json"
    Write-Warn '  添加: { "gitBashPath": "C:/Program Files/Git/bin/bash.exe" }'
}

# ======================== 6. 验证安装结果 ========================
Write-Step "Step 6: 验证安装"

$allOk = $true

# 验证 Git
try {
    $gitVer = & git --version 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "✓ Git: $gitVer"
    } else { throw }
} catch {
    Write-Warn "✗ Git: 当前会话不可用（重启 PowerShell 后应正常）"
    $allOk = $false
}

# 验证 Claude Code
try {
    $cVer = & claude --version 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Ok "✓ Claude Code: $cVer"
    } else { throw }
} catch {
    Write-Warn "✗ Claude Code: 当前会话不可用（重启 PowerShell 后应正常）"
    $allOk = $false
}

# 检查二进制文件是否存在
$claudeExePath = "$env:USERPROFILE\.local\bin\claude.exe"
if (Test-Path $claudeExePath) {
    Write-Ok "✓ claude.exe 已就位: $claudeExePath"
} else {
    Write-Err "✗ claude.exe 未找到: $claudeExePath"
    $allOk = $false
}

# ======================== 7. 完成提示 ========================
Write-Host ""
Write-Host "========================================" -ForegroundColor $(if ($allOk) { "Green" } else { "Yellow" })
if ($allOk) {
    Write-Host "  安装完成！" -ForegroundColor Green
} else {
    Write-Host "  安装完成（需重启终端）" -ForegroundColor Yellow
}
Write-Host "========================================" -ForegroundColor $(if ($allOk) { "Green" } else { "Yellow" })
Write-Host ""
Write-Host "下一步操作：" -ForegroundColor White
Write-Host ""
Write-Host "  1. 重新打开 PowerShell（使 PATH 生效）" -ForegroundColor Gray
Write-Host "  2. 进入你的项目目录: cd C:\your\project" -ForegroundColor Gray
Write-Host "  3. 启动 Claude Code: claude" -ForegroundColor Gray
Write-Host "  4. 首次启动会自动打开浏览器进行账号授权" -ForegroundColor Gray
Write-Host "     （需要 Claude Pro / Max / Teams / Enterprise 账号）" -ForegroundColor Gray
Write-Host ""
Write-Host "常用命令：" -ForegroundColor White
Write-Host "  claude --version    # 查看版本" -ForegroundColor Gray
Write-Host "  claude --help       # 查看帮助" -ForegroundColor Gray
Write-Host "  claude doctor       # 诊断安装问题" -ForegroundColor Gray
Write-Host ""
Write-Host "如遇到问题，请参阅官方文档：" -ForegroundColor White
Write-Host "  https://code.claude.com/docs/en/setup" -ForegroundColor Gray
Write-Host ""
