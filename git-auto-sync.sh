#!/bin/bash

# Git Auto Sync for macOS
# 自动提交、推送并优选到多个分支

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
GRAY='\033[0;90m'
NC='\033[0m'

# 存储结果
declare -a SELECTED_COMMITS=()
declare -a SUCCESS_BRANCHES=()
declare -a FAILED_BRANCHES=()

# 打印函数
info() { echo -e "${BLUE}ℹ${NC} $1"; }
success() { echo -e "${GREEN}✓${NC} $1"; }
warn() { echo -e "${YELLOW}⚠${NC} $1"; }
error() { echo -e "${RED}✗${NC} $1"; }
header() { echo -e "${CYAN}$1${NC}"; }
dim() { echo -e "${GRAY}$1${NC}"; }

# 显示帮助
show_help() {
    cat << 'EOF'
Git Auto Sync for macOS

用法:
  ./git-auto-sync.sh [选项] <目标分支1> [目标分支2] ...

选项:
  -n <数量>     选择最近N个提交
  -d <天数>     选择最近N天内的提交
  -r <hash,...> 指定commit hash(逗号分隔多个)
  -h            显示帮助

示例:
  ./git-auto-sync.sh develop main
  ./git-auto-sync.sh -n 3 develop staging
  ./git-auto-sync.sh -d 7 develop
  ./git-auto-sync.sh -r abc123,def456 main

EOF
}

# 获取当前分支
current_branch() {
    git rev-parse --abbrev-ref HEAD
}

# 检查git仓库
check_repo() {
    if ! git rev-parse --git-dir &>/dev/null; then
        error "当前目录不是Git仓库"
        exit 1
    fi
}

# 是否有未提交更改
has_changes() {
    [[ -n $(git status --porcelain) ]]
}

# 自动提交
auto_commit() {
    info "发现未提交更改，正在提交..."
    git add -A
    read -p "输入提交信息(回车使用默认): " msg
    [[ -z "$msg" ]] && msg="Auto commit: $(date '+%Y-%m-%d %H:%M:%S')"
    git commit -m "$msg" &>/dev/null
    success "已提交: $msg"
}

# 获取最近N个commit（从旧到新）
get_recent() {
    git log --pretty=format:'%H' -n "$1" | awk '{a[i++]=$0} END {for (j=i-1; j>=0; j--) print a[j]}'
}

# 获取最近N天的commit
get_by_days() {
    git log --since="$1 days ago" --pretty=format:'%H' --reverse
}

# 解析hash列表
parse_hashes() {
    IFS=',' read -ra hashes <<< "$1"
    for h in "${hashes[@]}"; do
        h=$(echo "$h" | tr -d ' ')
        git rev-parse --verify "$h" 2>/dev/null && git rev-parse "$h"
    done
}

# 显示提交信息
show_commit() {
    local hash=$1
    local msg=$(git log -1 --pretty=%s "$hash" 2>/dev/null || echo "N/A")
    local author=$(git log -1 --pretty=%an "$hash" 2>/dev/null || echo "N/A")
    local date=$(git log -1 --pretty=%ci "$hash" 2>/dev/null | cut -d' ' -f1-2 || echo "N/A")
    echo -e "  ${CYAN}${hash:0:8}${NC} ${msg:0:50}"
    echo -e "     ${GRAY}作者:${NC} $author  ${GRAY}时间:${NC} $date"
}

# 显示选中的commits
show_selected() {
    header "\n📋 选中的提交 (${#SELECTED_COMMITS[@]}个)"
    echo "────────────────────────────────────────"
    for h in "${SELECTED_COMMITS[@]}"; do
        show_commit "$h"
    done
    echo "────────────────────────────────────────"
}

# 获取或创建分支
get_branch() {
    local branch=$1
    if git show-ref --verify --quiet "refs/heads/$branch"; then
        info "分支 $branch 已存在"
        return 0
    fi
    if git ls-remote --heads origin "$branch" 2>/dev/null | grep -q "$branch"; then
        info "从远端拉取 $branch..."
        git checkout -b "$branch" "origin/$branch" &>/dev/null && return 0
    fi
    warn "分支 $branch 不存在，跳过"
    return 1
}

# cherry-pick到目标分支
cherry_pick_to() {
    local branch=$1
    shift
    local commits=("$@")
    local failed_hash=""
    local error_msg=""

    # 切换分支
    if ! git checkout "$branch" &>/dev/null; then
        echo "切换分支失败: $branch"
        return 1
    fi
    git pull origin "$branch" &>/dev/null || true

    # 依次cherry-pick
    for hash in "${commits[@]}"; do
        local short_hash="${hash:0:8}"
        local msg=$(git log -1 --pretty=%s "$hash" 2>/dev/null || echo "N/A")

        if ! git cherry-pick "$hash" &>/dev/null; then
            # 获取错误信息
            error_msg=$(git cherry-pick "$hash" 2>&1 | head -3)
            failed_hash="${short_hash} - ${msg}"
            git cherry-pick --abort &>/dev/null || true
            echo "cherry-pick失败|${failed_hash}|${error_msg}"
            return 1
        fi
    done
    return 0
}

# 主函数
main() {
    # 检查帮助
    for arg in "$@"; do
        [[ "$arg" == "-h" || "$arg" == "--help" ]] && { show_help; exit 0; }
    done

    # 环境检查
    command -v git &>/dev/null || { error "Git未安装"; exit 1; }
    check_repo

    # 参数
    local mode="latest" count=1 days=0 hash_str=""
    local branches=()
    local changes_committed=false  # 标记是否已提交未保存更改

    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -n) mode="count"; shift; count="${1:?需要指定数量}"; shift ;;
            -d) mode="days"; shift; days="${1:?需要指定天数}"; shift ;;
            -r) mode="range"; shift; hash_str="${1:?需要指定hash}"; shift ;;
            -h|--help) show_help; exit 0 ;;
            -*) error "未知选项: $1"; exit 1 ;;
            *) branches+=("$1"); shift ;;
        esac
    done

    [[ ${#branches[@]} -eq 0 ]] && { error "请指定至少一个目标分支"; show_help; exit 1; }

    local source=$(current_branch)
    header "🚀 Git Auto Sync"
    info "当前分支: $source\n"

    # 获取commits
    case $mode in
        latest)
            # 默认模式：检查是否有未提交更改
            if has_changes; then
                header "\n📝 检测到未提交的更改"
                git status -s
                echo ""
                read -p "请输入提交信息: " commit_msg
                [[ -z "$commit_msg" ]] && commit_msg="Auto commit: $(date '+%Y-%m-%d %H:%M:%S')"

                info "正在提交..."
                git add -A
                git commit -m "$commit_msg" &>/dev/null
                success "已提交: $commit_msg"

                changes_committed=true
                SELECTED_COMMITS=("$(git rev-parse HEAD)")
            else
                info "模式: 最新提交"
                SELECTED_COMMITS=("$(git rev-parse HEAD)")
            fi
            ;;
        count)
            info "模式: 最近 $count 个提交"
            local tmpfile=$(mktemp)
            get_recent "$count" > "$tmpfile"
            # 确保文件末尾有换行符
            echo "" >> "$tmpfile"
            while IFS= read -r line; do
                [[ -n "$line" ]] && SELECTED_COMMITS+=("$line")
            done < "$tmpfile"
            rm -f "$tmpfile"
            ;;
        days)
            info "模式: 最近 $days 天的提交"
            local tmpfile=$(mktemp)
            get_by_days "$days" > "$tmpfile"
            echo "" >> "$tmpfile"
            while IFS= read -r line; do
                [[ -n "$line" ]] && SELECTED_COMMITS+=("$line")
            done < "$tmpfile"
            rm -f "$tmpfile"
            [[ ${#SELECTED_COMMITS[@]} -eq 0 ]] && { warn "该时间段内无提交"; exit 0; }
            ;;
        range)
            info "模式: 指定hash"
            local tmpfile=$(mktemp)
            parse_hashes "$hash_str" > "$tmpfile"
            echo "" >> "$tmpfile"
            while IFS= read -r line; do
                [[ -n "$line" ]] && SELECTED_COMMITS+=("$line")
            done < "$tmpfile"
            rm -f "$tmpfile"
            [[ ${#SELECTED_COMMITS[@]} -eq 0 ]] && { error "无有效hash"; exit 1; }
            ;;
    esac

    show_selected

    # 确认执行
    read -p $'\n确认执行? (y/n): ' confirm
    [[ ! "$confirm" =~ ^[Yy]$ ]] && { info "已取消"; exit 0; }

    # 提交未保存更改（非默认模式下）
    if [[ "$changes_committed" == false ]] && has_changes; then
        read -p "有未提交更改，是否提交? (y/n): " ans
        [[ "$ans" =~ ^[Yy]$ ]] && auto_commit
    fi

    # 推送源分支
    echo ""
    info "推送源分支 $source..."
    git push origin "$source" &>/dev/null
    success "源分支已推送"

    # 获取远端信息
    git fetch origin &>/dev/null

    header "\n📤 开始优选到目标分支"
    echo ""

    # 处理每个目标分支
    for target in "${branches[@]}"; do
        [[ "$target" == "$source" ]] && { warn "跳过源分支: $target\n"; continue; }

        info "处理分支: $target"

        if ! get_branch "$target"; then
            FAILED_BRANCHES+=("$target")
            echo ""
            continue
        fi

        local cherry_result=""
        local cherry_exit=0
        cherry_result=$(cherry_pick_to "$target" "${SELECTED_COMMITS[@]}" 2>&1) || cherry_exit=$?

        if [[ $cherry_exit -eq 0 ]]; then
            if git push origin "$target" &>/dev/null; then
                success "$target 优选并推送成功"
                SUCCESS_BRANCHES+=("$target")
            else
                error "$target 推送失败"
                FAILED_BRANCHES+=("$target (推送失败)")
            fi
        else
            # 解析错误信息
            local fail_info=""
            if [[ "$cherry_result" == *"cherry-pick失败"* ]]; then
                fail_info=$(echo "$cherry_result" | grep "cherry-pick失败" | cut -d'|' -f2-)
            else
                fail_info="$cherry_result"
            fi
            error "$target 优选失败"
            dim "    失败原因: $fail_info"
            FAILED_BRANCHES+=("$target (优选失败: $fail_info)")
        fi

        git checkout "$source" &>/dev/null || true
        echo ""
    done

    # 显示结果报告
    header "\n📊 操作结果报告"
    echo "════════════════════════════════════════════════════════════"

    # 提交信息
    header "\n📝 提交的代码"
    dim "────────────────────────────────────────"
    for h in "${SELECTED_COMMITS[@]}"; do
        show_commit "$h"
    done
    dim "────────────────────────────────────────"

    # 成功分支
    header "\n✅ 优选成功的分支 (${#SUCCESS_BRANCHES[@]}个)"
    if [[ ${#SUCCESS_BRANCHES[@]} -gt 0 ]]; then
        for b in "${SUCCESS_BRANCHES[@]}"; do
            success "  • $b"
        done
    else
        dim "  (无)"
    fi

    # 失败分支
    header "\n❌ 优选失败的分支 (${#FAILED_BRANCHES[@]}个)"
    if [[ ${#FAILED_BRANCHES[@]} -gt 0 ]]; then
        for b in "${FAILED_BRANCHES[@]}"; do
            error "  • $b"
        done
    else
        dim "  (无)"
    fi

    echo ""
    echo "════════════════════════════════════════════════════════════"
    success "所有操作已完成!\n"
}

trap 'echo ""; error "操作被中断"; exit 1' INT
main "$@"
