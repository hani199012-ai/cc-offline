# Claude Code Windows 离线安装说明

## 适用场景

中国大陆网络无法直接访问 claude.ai，通过本方案：
1. 在**可访问外网的机器**（或翻墙后）运行下载脚本，把所有安装包下载到本地
2. 将文件拷贝到**目标 Windows 机器**，运行安装脚本完成离线安装

---

## 文件说明

| 文件 | 用途 | 运行环境 |
|------|------|----------|
| `1_download_resources.ps1` | 下载所有安装包到本地 | 有外网访问的机器 |
| `2_install_offline.ps1` | 离线安装 Git + Claude Code | 目标 Windows 机器 |

---

## 使用步骤

### 第一步：下载资源（在可上网机器执行）

```powershell
# 以普通用户身份打开 PowerShell，进入脚本所在目录
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
.\1_download_resources.ps1
```

下载完成后会生成 `ClaudeCode_Offline\` 文件夹，结构如下：
```
ClaudeCode_Offline\
├── git\
│   ├── Git-x.x.x-64-bit.exe     # Git for Windows 安装包
│   └── git_info.json
├── claude\
│   ├── install.ps1               # 官方安装脚本（备用）
│   ├── claude-windows.exe        # Claude Code 二进制
│   └── claude_info.json
└── MANIFEST.json                 # 文件校验清单
```

### 第二步：拷贝到目标机器

将以下两个内容复制到目标 Windows 机器的同一目录：
- `2_install_offline.ps1`
- `ClaudeCode_Offline\` 文件夹

### 第三步：安装（在目标机器执行）

**推荐以管理员身份运行**（安装 Git 需要管理员权限）：

```powershell
# 右键 PowerShell → 以管理员身份运行
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
.\2_install_offline.ps1
```

常用参数：
```powershell
# 如果目标机器已安装 Git，跳过 Git 安装
.\2_install_offline.ps1 -SkipGit

# 强制重新安装（覆盖现有版本）
.\2_install_offline.ps1 -Force

# 指定资源目录（非默认路径时使用）
.\2_install_offline.ps1 -ResourceDir "D:\Packages\ClaudeCode_Offline"
```

### 第四步：首次使用

重新打开 PowerShell，进入项目目录后运行：
```powershell
claude
```

首次启动会自动打开浏览器，登录 Anthropic 账号完成授权（需要 **Pro/Max/Teams/Enterprise** 账号，免费账号不支持）。

---

## 系统要求

| 组件 | 要求 |
|------|------|
| OS | Windows 10 1809+ 或 Windows 11 |
| 架构 | x64（AMD64）|
| Git | Git for Windows（脚本自动安装）|
| Node.js | **不需要**（原生安装方式）|
| 账号 | Claude Pro / Max / Teams / Enterprise |

---

## 常见问题

**Q: 安装后运行 `claude` 提示"不是可识别的命令"**  
A: 关闭当前 PowerShell，重新打开后再试（PATH 需要重启终端生效）。

**Q: Git 安装失败**  
A: 需要管理员权限。右键 PowerShell → 以管理员身份运行，再执行安装脚本。

**Q: Claude Code 二进制下载失败**  
A: 手动访问以下地址下载，保存为 `ClaudeCode_Offline\claude\claude-windows.exe`：  
`https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases/latest/claude-windows-x64.exe`

**Q: 首次 `claude` 登录时报网络错误**  
A: 首次认证需要访问 `api.anthropic.com` 和 `claude.ai`，需要保证目标机器能访问这两个域名（可通过代理）。

**Q: 提示找不到 Git Bash**  
A: 手动在 `%USERPROFILE%\.claude\settings.json` 中添加：  
```json
{ "gitBashPath": "C:/Program Files/Git/bin/bash.exe" }
```

---

## 相关链接

- 官方安装文档：https://code.claude.com/docs/en/setup
- Claude Code 高级配置：https://code.claude.com/docs/en/advanced-setup
