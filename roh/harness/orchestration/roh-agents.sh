#!/usr/bin/env bash
#
# roh-agents — git worktree coordination layer for the ROH multi-agent harness.
#
# Each ROH agent runs in its own git worktree on a dedicated feature branch,
# giving every agent a physically isolated filesystem. This prevents the
# cross-agent file clobbering, unstaged-change pollution, and context bleed
# that occur when several AI coding agents (Claude Code / Codex / OpenCode)
# share a single working tree.
#
# Inspired by entireio/git-sync: git worktrees treated as agent runtimes.
#
#   Git           -> repository state layer
#   git worktree  -> parallel workspace isolation
#   roh-agents    -> agent workspace coordination layer
#
# Usage:
#   roh-agents init                  create a worktree for every registered agent
#   roh-agents up    <agent|all>     create one (or all) agent worktree(s)
#   roh-agents down  <agent|all>     remove one (or all) agent worktree(s)
#   roh-agents sync  [--rebase]      fetch base; report (or rebase) each worktree
#   roh-agents status                show the state of every agent worktree
#   roh-agents list                  print the agent registry
#   roh-agents prune [--branches]    drop stale worktrees (and merged branches)
#   roh-agents help
#
# Flags:
#   --force      with 'down': remove a worktree even if it has uncommitted work
#   --rebase     with 'sync': rebase each clean worktree onto the base branch
#   --branches   with 'prune': also delete agent branches already merged to base
#
# Env:
#   ROH_AGENTS_REGISTRY   path to the registry file (default: ./agents.conf
#                         next to this script)
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REGISTRY="${ROH_AGENTS_REGISTRY:-$SCRIPT_DIR/agents.conf}"

# Registry-overridable defaults.
BASE_BRANCH="main"
REMOTE="origin"
WORKSPACE_DIR=".worktrees"

# Parsed registry rows (index-aligned).
AGENT_NAMES=()
AGENT_BRANCHES=()
AGENT_ROLES=()

# ---------------------------------------------------------------- output ----
info() { printf '  %s\n'      "$*"; }
ok()   { printf '  [ok] %s\n' "$*"; }
warn() { printf '  [!] %s\n'  "$*" >&2; }
die()  { printf '  [x] %s\n'  "$*" >&2; exit 1; }

trim() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  s="${s%"${s##*[![:space:]]}"}"
  printf '%s' "$s"
}

# -------------------------------------------------------------- registry ----
parse_registry() {
  [ -f "$REGISTRY" ] || die "registry not found: $REGISTRY"
  local line key val name branch role
  while IFS= read -r line || [ -n "$line" ]; do
    line="${line%%#*}"
    line="$(trim "$line")"
    [ -z "$line" ] && continue
    if [[ "$line" == @* ]]; then
      key="$(trim "${line#@}")"; key="$(trim "${key%%=*}")"
      val="$(trim "${line#*=}")"
      case "$key" in
        base_branch)   BASE_BRANCH="$val" ;;
        remote)        REMOTE="$val" ;;
        workspace_dir) WORKSPACE_DIR="$val" ;;
        *)             warn "unknown config key: @$key" ;;
      esac
      continue
    fi
    IFS='|' read -r name branch role <<<"$line"
    name="$(trim "${name:-}")"
    branch="$(trim "${branch:-}")"
    role="$(trim "${role:-}")"
    [ -z "$name" ] && continue
    [ -z "$branch" ] && die "agent '$name' has no branch in registry"
    AGENT_NAMES+=("$name")
    AGENT_BRANCHES+=("$branch")
    AGENT_ROLES+=("$role")
  done <"$REGISTRY"
  [ "${#AGENT_NAMES[@]}" -gt 0 ] || die "registry has no agents: $REGISTRY"
}

agent_index() {
  local target="$1" i
  for i in "${!AGENT_NAMES[@]}"; do
    [ "${AGENT_NAMES[$i]}" = "$target" ] && { printf '%s' "$i"; return 0; }
  done
  return 1
}

# ------------------------------------------------------------------ git -----
REPO_ROOT=""
BASE_REF=""

init_git() {
  REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null)" \
    || die "not inside a git repository"
  if git show-ref --verify --quiet "refs/remotes/$REMOTE/$BASE_BRANCH"; then
    BASE_REF="$REMOTE/$BASE_BRANCH"
  elif git show-ref --verify --quiet "refs/heads/$BASE_BRANCH"; then
    BASE_REF="$BASE_BRANCH"
  else
    die "base branch '$BASE_BRANCH' not found locally or on '$REMOTE'"
  fi
}

wt_path() { printf '%s/%s/%s' "$REPO_ROOT" "$WORKSPACE_DIR" "$1"; }

branch_in_use() {
  git worktree list --porcelain | grep -qx "branch refs/heads/$1"
}

# ---------------------------------------------------------------- commands --
up_one() {
  local idx="$1"
  local name="${AGENT_NAMES[$idx]}" branch="${AGENT_BRANCHES[$idx]}"
  local path; path="$(wt_path "$name")"
  if [ -d "$path" ]; then
    info "$name: worktree already present  ->  $path"
    return 0
  fi
  mkdir -p "$(dirname "$path")"
  if git show-ref --verify --quiet "refs/heads/$branch"; then
    git worktree add "$path" "$branch" >/dev/null
  elif git show-ref --verify --quiet "refs/remotes/$REMOTE/$branch"; then
    git worktree add "$path" -b "$branch" "$REMOTE/$branch" >/dev/null
  else
    git worktree add "$path" -b "$branch" "$BASE_REF" >/dev/null
  fi
  ok "$name: worktree ready  ($branch)  ->  $path"
}

down_one() {
  local idx="$1"
  local name="${AGENT_NAMES[$idx]}"
  local path; path="$(wt_path "$name")"
  if [ ! -d "$path" ]; then
    info "$name: no worktree to remove"
    return 0
  fi
  if [ -n "$(git -C "$path" status --porcelain)" ] && [ "${FORCE:-0}" != "1" ]; then
    warn "$name: worktree has uncommitted changes; re-run 'down $name --force' to remove"
    return 0
  fi
  if [ "${FORCE:-0}" = "1" ]; then
    git worktree remove --force "$path"
  else
    git worktree remove "$path"
  fi
  ok "$name: worktree removed"
}

resolve_targets() {
  local arg="${1:-}"
  [ -n "$arg" ] || die "expected an agent name or 'all'"
  if [ "$arg" = "all" ]; then
    TARGETS=("${!AGENT_NAMES[@]}")
  else
    local idx
    idx="$(agent_index "$arg")" || die "unknown agent: $arg  (try 'roh-agents list')"
    TARGETS=("$idx")
  fi
}

cmd_init() {
  info "creating worktrees for ${#AGENT_NAMES[@]} agent(s) under $WORKSPACE_DIR/"
  local i
  for i in "${!AGENT_NAMES[@]}"; do up_one "$i"; done
}

cmd_up() {
  local TARGETS=(); resolve_targets "${1:-}"
  local i
  for i in "${TARGETS[@]}"; do up_one "$i"; done
}

cmd_down() {
  local TARGETS=(); resolve_targets "${1:-}"
  local i
  for i in "${TARGETS[@]}"; do down_one "$i"; done
}

cmd_status() {
  printf '  %-18s %-22s %-9s %-7s %s\n' AGENT BRANCH WORKTREE STATE 'BEHIND/AHEAD'
  printf '  %-18s %-22s %-9s %-7s %s\n' ------ ------ -------- ----- ------------
  local i name branch path wt state ab
  for i in "${!AGENT_NAMES[@]}"; do
    name="${AGENT_NAMES[$i]}"; branch="${AGENT_BRANCHES[$i]}"
    path="$(wt_path "$name")"
    if [ -d "$path" ]; then
      wt="present"
      if [ -n "$(git -C "$path" status --porcelain)" ]; then state="dirty"; else state="clean"; fi
      ab="$(git -C "$path" rev-list --left-right --count "$BASE_REF...HEAD" 2>/dev/null || printf '? ?')"
      ab="${ab//$'\t'//}"
    else
      wt="absent"; state="-"; ab="-"
    fi
    printf '  %-18s %-22s %-9s %-7s %s\n' "$name" "$branch" "$wt" "$state" "$ab"
  done
}

cmd_sync() {
  info "fetching '$REMOTE' ..."
  git fetch --prune "$REMOTE" >/dev/null 2>&1 || warn "fetch failed (offline?) — using local refs"
  init_git  # re-resolve BASE_REF after fetch
  local i name branch path ab
  for i in "${!AGENT_NAMES[@]}"; do
    name="${AGENT_NAMES[$i]}"; branch="${AGENT_BRANCHES[$i]}"
    path="$(wt_path "$name")"
    [ -d "$path" ] || continue
    if [ "${REBASE:-0}" = "1" ]; then
      if [ -n "$(git -C "$path" status --porcelain)" ]; then
        warn "$name: dirty worktree — skipping rebase"
        continue
      fi
      if git -C "$path" rebase "$BASE_REF" >/dev/null 2>&1; then
        ok "$name: rebased onto $BASE_REF"
      else
        git -C "$path" rebase --abort >/dev/null 2>&1 || true
        warn "$name: rebase onto $BASE_REF has conflicts — resolve manually in $path"
      fi
    else
      ab="$(git -C "$path" rev-list --left-right --count "$BASE_REF...HEAD" 2>/dev/null || printf '? ?')"
      info "$name: behind/ahead $BASE_REF = ${ab//$'\t'//}"
    fi
  done
  [ "${REBASE:-0}" = "1" ] \
    || info "run 'roh-agents sync --rebase' to rebase clean worktrees onto $BASE_REF"
}

cmd_list() {
  info "registry: $REGISTRY"
  info "base=$BASE_BRANCH  remote=$REMOTE  workspace=$WORKSPACE_DIR/"
  printf '\n'
  local i
  for i in "${!AGENT_NAMES[@]}"; do
    printf '  %-18s %-22s %s\n' "${AGENT_NAMES[$i]}" "${AGENT_BRANCHES[$i]}" "${AGENT_ROLES[$i]}"
  done
}

cmd_prune() {
  git worktree prune
  ok "stale worktree metadata pruned"
  [ "${BRANCHES:-0}" = "1" ] || { info "run 'roh-agents prune --branches' to also drop merged agent branches"; return 0; }
  local i branch
  for i in "${!AGENT_NAMES[@]}"; do
    branch="${AGENT_BRANCHES[$i]}"
    git show-ref --verify --quiet "refs/heads/$branch" || continue
    branch_in_use "$branch" && { info "$branch: still checked out in a worktree — kept"; continue; }
    if git branch --merged "$BASE_REF" --format '%(refname:short)' | grep -qx "$branch"; then
      git branch -d "$branch" >/dev/null && ok "deleted merged branch: $branch"
    else
      info "$branch: not merged into $BASE_REF — kept"
    fi
  done
}

usage() {
  sed -n '3,40p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

# ------------------------------------------------------------------ main ----
main() {
  local cmd="${1:-help}"; shift || true

  # Pull recognised flags out of the argument list.
  FORCE=0; REBASE=0; BRANCHES=0
  local args=()
  local a
  for a in "$@"; do
    case "$a" in
      --force)    FORCE=1 ;;
      --rebase)   REBASE=1 ;;
      --branches) BRANCHES=1 ;;
      -h|--help)  usage; exit 0 ;;
      *)          args+=("$a") ;;
    esac
  done

  case "$cmd" in
    help|-h|--help) usage; exit 0 ;;
  esac

  parse_registry
  init_git

  case "$cmd" in
    init)   cmd_init ;;
    up)     cmd_up   "${args[0]:-}" ;;
    down)   cmd_down "${args[0]:-}" ;;
    sync)   cmd_sync ;;
    status) cmd_status ;;
    list)   cmd_list ;;
    prune)  cmd_prune ;;
    *)      die "unknown command: $cmd  (try 'roh-agents help')" ;;
  esac
}

main "$@"
