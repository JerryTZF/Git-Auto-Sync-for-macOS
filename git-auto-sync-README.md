# Git Auto Sync for macOS

专为 macOS 设计的 Git 自动化脚本，自动提交代码、推送到远端，并将提交优选(cherry-pick)到指定分支。

## ✨ 功能特性

1. **自动提交推送** - 自动提交未保存的更改并推送到远端
2. **多分支优选** - 将提交 cherry-pick 到多个目标分支
3. **自动拉取分支** - 本地不存在的分支自动从远端拉取
4. **智能冲突处理** - 冲突时自动跳过并继续处理其他分支
5. **多提交支持** - 支持最近N个、最近N天、指定hash等多种提交选择方式
6. **美观报告** - 详细的操作结果报告，显示成功/失败的分支和提交信息

## 📋 系统要求

- macOS (或 Linux)
- Bash 3.2+ (macOS 自带)
- Git 2.0+

## 🚀 安装

```bash
# 1. 下载脚本
curl -O https://raw.githubusercontent.com/yourname/git-auto-sync/main/git-auto-sync.sh

# 2. 添加执行权限
chmod +x git-auto-sync.sh

# 3. 可选：移动到 PATH 目录
mv git-auto-sync.sh /usr/local/bin/git-auto-sync
```

## 📖 使用方法

```bash
git-auto-sync.sh [选项] <目标分支1> [目标分支2] ...
```

### 选项说明

| 选项 | 说明 | 示例 |
|------|------|------|
| `-n <数量>` | 选择最近 N 个提交 | `-n 3` |
| `-d <天数>` | 选择最近 N 天内的提交 | `-d 7` |
| `-r <hash,...>` | 指定 commit hash (逗号分隔) | `-r abc123,def456` |
| `-h` | 显示帮助 | `-h` |

### 使用示例

#### 默认模式（自动检测未提交更改）

```bash
# 不指定任何选项，自动检测未提交更改
./git-auto-sync.sh develop staging
```

**流程：**
1. 检测是否有未提交的更改
2. 如果有，显示 `git status`，交互式输入提交信息
3. 提交代码并推送到当前分支的远端
4. 将该提交优选到指定的目标分支

**示例交互：**
```
📝 检测到未提交的更改
 M README.md
 M src/main.js

请输入提交信息: Update docs and fix bug
ℹ 正在提交...
✓ 已提交: Update docs and fix bug
ℹ 推送到远端...
✓ 已推送
```

#### 选择最近 N 个提交

```bash
# 推送最近 3 个提交到 develop
./git-auto-sync.sh -n 3 develop

# 推送最近 3 个提交到 develop 和 staging
./git-auto-sync.sh -n 3 develop staging
```

#### 选择最近 N 天的提交

```bash
# 推送最近 7 天的所有提交到 develop
./git-auto-sync.sh -d 7 develop
```

#### 指定 commit hash

```bash
# 推送指定 commit 到 main
./git-auto-sync.sh -r abc1234 main

# 推送多个 commits 到 develop (逗号分隔)
./git-auto-sync.sh -r abc1234,def5678,ghi9012 develop

# 可以使用短 hash
./git-auto-sync.sh -r a1b2c3d,d4e5f6g main staging
```

## 🔄 工作流程

### 默认模式（无参数）

1. **检测未提交更改** - 检查工作区是否有未提交的代码
2. **交互式提交** - 如有未提交更改，显示 `git status` 并提示输入提交信息
3. **推送到远端** - 提交代码并推送到当前分支的远端
4. **优选到目标分支** - 将最新提交 cherry-pick 到指定的目标分支

### 指定参数模式（-n/-d/-r）

1. **选择提交** - 根据参数确定要处理的提交（最近N个/最近N天/指定hash）
2. **显示预览** - 展示选中的提交列表并确认
3. **检查未提交更改** - 询问是否提交未保存的更改
4. **推送源分支** - 将当前分支推送到远端
5. **处理目标分支** - 对每个目标分支执行 cherry-pick 并推送

## 📊 输出示例

```
🚀 Git Auto Sync
ℹ 当前分支: feature/login

模式: 最近 3 个提交

📋 选中的提交 (3个)
────────────────────────────────────────
  a1b2c3d4 Fix login validation bug
     作者: John Doe  时间: 2024-01-15 10:30
  b2c3d4e5 Add user profile page
     作者: John Doe  时间: 2024-01-15 09:15
  c3d4e5f6 Update API documentation
     作者: John Doe  时间: 2024-01-14 18:00
────────────────────────────────────────

确认执行? (y/n): y

ℹ 推送源分支 feature/login...
✓ 源分支已推送

📤 开始优选到目标分支

ℹ 处理分支: develop
ℹ 分支 develop 已存在
✓ develop 优选并推送成功

ℹ 处理分支: staging
ℹ 分支 staging 已存在
✓ staging 优选并推送成功

ℹ 处理分支: main
ℹ 分支 main 已存在
✗ main 优选失败(冲突)

════════════════════════════════════════════════════════════

📝 提交的代码
────────────────────────────────────────
  a1b2c3d4 Fix login validation bug
     作者: John Doe  时间: 2024-01-15 10:30
  b2c3d4e5 Add user profile page
     作者: John Doe  时间: 2024-01-15 09:15
  c3d4e5f6 Update API documentation
     作者: John Doe  时间: 2024-01-14 18:00
────────────────────────────────────────

✅ 优选成功的分支 (2个)
  ✓ • develop
  ✓ • staging

❌ 优选失败的分支 (1个)
  ✗ • main

════════════════════════════════════════════════════════════
✓ 所有操作已完成!
```

## ⚠️ 注意事项

1. **默认模式自动提交** - 不指定 `-n/-d/-r` 时，脚本会自动检测未提交更改并交互式提交
2. **冲突处理** - 如果 cherry-pick 出现冲突，脚本会自动中止并标记该分支为失败
3. **提交顺序** - 多个提交会按时间顺序（从旧到新）依次 cherry-pick
4. **失败即停止** - 某个提交在目标分支失败时，该分支剩余的提交不会继续
5. **分支权限** - 确保有权限推送所有指定的目标分支

## 🔧 故障排除

### "当前目录不是Git仓库"
请确保在 Git 仓库目录下运行脚本。

### "分支 xxx 不存在"
- 本地和远端都不存在该分支
- 脚本会跳过并继续处理其他分支

### cherry-pick 失败
- 通常是由于代码冲突
- 脚本会自动跳过该分支
- 手动解决冲突后需要重新运行

## 📝 快捷别名

添加到 `~/.zshrc` 或 `~/.bash_profile`：

```bash
alias gsync='/path/to/git-auto-sync.sh'

# 使用
gsync -n 3 develop staging
```

## 📄 License

MIT License
