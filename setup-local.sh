#!/bin/bash

################################################################################
# setup-local.sh - Set up skills for Claude Code local sessions
#
# 用法 | Usage:
#   ./setup-local.sh              # 安装仓库技能 + 同步账户技能
#                                 # Install repo skills + sync account skills
#   ./setup-local.sh --repo-only  # 仅安装本仓库的 Seedance 技能
#                                 # Only install this repo's Seedance skills
#   ./setup-local.sh --sync-only  # 仅同步 claude.ai 账户技能
#                                 # Only sync claude.ai account skills
#   ./setup-local.sh --check      # 只检查，不做改动 | Check only, change nothing
#
# 关于连接器 | About connectors:
# 本脚本不配置 MCP 连接器。连接器使用 OAuth 图形化登录流程，无法脚本化。
# 在本地会话中，点击输入框旁的 + 按钮 → Connectors 添加。
# This script does not configure MCP connectors. Connectors use a graphical
# OAuth flow that cannot be scripted. In a local session, add them with the
# + button next to the prompt box -> Connectors.
################################################################################

set -u

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

ok()   { echo -e "${GREEN}✓${NC} $1"; }
warn() { echo -e "${YELLOW}⚠${NC} $1"; }
err()  { echo -e "${RED}✗${NC} $1"; }
info() { echo -e "${CYAN}·${NC} $1"; }
head_() {
    echo -e "${BLUE}╔═══════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║${NC} $1"
    echo -e "${BLUE}╚═══════════════════════════════════════════════════════════╝${NC}"
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS_DIR="$HOME/.claude/skills"
SYNCED_DIR="$SKILLS_DIR/synced"

DO_REPO=1
DO_SYNC=1
CHECK_ONLY=0

case "${1:-}" in
    --repo-only) DO_SYNC=0 ;;
    --sync-only) DO_REPO=0 ;;
    --check)     CHECK_ONLY=1 ;;
    --help|-h)   sed -n '4,19p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    "")          ;;
    *)           err "Unknown option: $1"; exit 2 ;;
esac

################################################################################
# 报告当前状态 | Report current state
################################################################################
report_state() {
    head_ "当前状态 | Current state"

    if [ -d "$SKILLS_DIR" ]; then
        # 个人技能（synced 是保留目录，单独统计）
        # Personal skills (synced is a reserved directory, counted separately)
        local personal
        personal=$(find "$SKILLS_DIR" -maxdepth 1 -mindepth 1 -type d ! -name synced 2>/dev/null | wc -l | tr -d ' ')
        ok "个人技能 | Personal skills: $personal  ($SKILLS_DIR)"
    else
        warn "技能目录尚不存在 | Skills directory does not exist yet: $SKILLS_DIR"
    fi

    if [ -d "$SYNCED_DIR" ]; then
        local synced
        synced=$(find "$SYNCED_DIR" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')
        ok "已同步的账户技能 | Synced account skills: $synced  ($SYNCED_DIR)"
        find "$SYNCED_DIR" -maxdepth 1 -mindepth 1 -type d -exec basename {} \; 2>/dev/null \
            | sort | sed 's/^/    · /'
    else
        warn "尚未同步账户技能 | Account skills not synced yet"
    fi
    echo ""
}

################################################################################
# 安装本仓库的 Seedance 技能 | Install this repo's Seedance skills
################################################################################
install_repo_skills() {
    head_ "1/2  安装仓库技能 | Install repo skills"

    if [ ! -x "$SCRIPT_DIR/install.sh" ] && [ ! -f "$SCRIPT_DIR/install.sh" ]; then
        err "install.sh not found next to this script"
        return 1
    fi

    bash "$SCRIPT_DIR/install.sh" --all
    echo ""
}

################################################################################
# 同步 claude.ai 账户技能 | Sync claude.ai account skills
#
# Claude Code 只在设置了 CLAUDE_CODE_SYNC_SKILLS=1 的非交互式运行（-p）中
# 下载账户技能。下载后它们会留在磁盘上，之后每个本地会话都会加载。
#
# Claude Code downloads account skills only during a non-interactive run (-p)
# with CLAUDE_CODE_SYNC_SKILLS=1 set. They persist on disk afterwards and every
# later local session loads them.
################################################################################
sync_account_skills() {
    head_ "2/2  同步账户技能 | Sync account skills"

    if ! command -v claude >/dev/null 2>&1; then
        err "找不到 claude 命令 | 'claude' command not found on PATH"
        info "安装 Claude Code CLI 后重试 | Install the Claude Code CLI, then re-run"
        info "https://code.claude.com/docs/en/quickstart"
        return 1
    fi

    info "运行同步中，首次可能需要一分钟…"
    info "Syncing, this can take a minute the first time..."
    echo ""

    # 提示内容不影响下载，只是让这次运行有事可做。
    # The prompt does not affect the download; it just gives the run something to do.
    if CLAUDE_CODE_SYNC_SKILLS=1 claude -p "Reply with the word: synced" >/dev/null 2>&1; then
        ok "同步完成 | Sync complete"
    else
        err "同步失败 | Sync failed"
        info "最常见原因是未登录 | The usual cause is not being signed in:"
        info "  claude auth login"
        info "或者账户上还没有启用任何技能。在桌面应用侧边栏的 Customize 中启用。"
        info "Or no skills are enabled on the account yet. Enable them under"
        info "Customize in the Desktop app sidebar, or in skills settings on claude.ai."
        return 1
    fi
    echo ""
}

################################################################################
main() {
    head_ "Claude Code 本地会话设置 | Local session setup"
    echo ""

    if [ "$CHECK_ONLY" -eq 1 ]; then
        report_state
        exit 0
    fi

    local failed=0
    [ "$DO_REPO" -eq 1 ] && { install_repo_skills || failed=1; }
    [ "$DO_SYNC" -eq 1 ] && { sync_account_skills || failed=1; }

    report_state

    head_ "下一步 | Next steps"
    echo ""
    echo "  1. 重启 Claude 桌面应用 | Restart the Claude desktop app"
    echo "  2. 新会话 → 环境下拉选 Local → 选择项目文件夹"
    echo "     New session -> environment dropdown -> Local -> pick a folder"
    echo "  3. 运行 /skills 确认技能已加载"
    echo "     Run /skills to confirm the skills loaded"
    echo ""
    echo "  连接器（Airtable、Gmail、Notion 等）需要图形化登录，无法脚本化："
    echo "  Connectors (Airtable, Gmail, Notion, ...) need a graphical sign-in"
    echo "  and cannot be scripted:"
    echo "     输入框旁的 + 按钮 → Connectors"
    echo "     the + button next to the prompt box -> Connectors"
    echo ""
    echo "  账户技能有变动时，重新运行 | After changing skills on claude.ai, re-run:"
    echo "     ./setup-local.sh --sync-only"
    echo ""

    exit "$failed"
}

main
