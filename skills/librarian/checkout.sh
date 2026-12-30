#!/usr/bin/env bash
set -euo pipefail

cache_root="${LIBRARIAN_CACHE_ROOT:-$HOME/.cache/checkouts}"
default_host="${LIBRARIAN_DEFAULT_HOST:-github.com}"
update_interval="${LIBRARIAN_UPDATE_INTERVAL:-3600}"
worktree_root="$cache_root/.worktrees"
now="$(date +%s)"

usage() {
  cat <<'EOF'
Usage:
  checkout.sh <repo> [--ref <ref>] [--refresh]
  checkout.sh --list
  checkout.sh --prune <days>

Prints the local path of a cached checkout of <repo> on stdout.
Everything else goes to stderr.

<repo> forms:
  owner/repo
  github.com/owner/repo
  https://github.com/owner/repo            (deep links work; their ref is ignored)
  git@github.com:owner/repo.git

Options:
  --ref <ref>     Tag, branch or commit. Prints a separate worktree pinned to
                  that ref, leaving the default-branch checkout untouched.
  --refresh       Fetch now instead of waiting for the update interval.
  --list          List cached checkouts as: idle-days, size, path.
  --prune <days>  Delete checkouts unused for more than <days> days, with
                  their worktrees. Checkouts with local changes are kept.

Layout:
  <root>/<host>/<owner>/<repo>                    default branch
  <root>/.worktrees/<host>/<owner>/<repo>/<ref>   pinned refs

Environment:
  LIBRARIAN_CACHE_ROOT        Cache root (default: ~/.cache/checkouts)
  LIBRARIAN_DEFAULT_HOST      Host for owner/repo shorthand (default: github.com)
  LIBRARIAN_UPDATE_INTERVAL   Seconds between fetches (default: 3600)
EOF
}

die() {
  echo "error: $1" >&2
  exit "${2:-2}"
}

read_epoch() {
  local value=0
  if [[ -f "$1" ]]; then
    value="$(cat "$1" 2>/dev/null || echo 0)"
  fi
  if [[ "$value" =~ ^[0-9]+$ ]]; then
    echo "$value"
  else
    echo 0
  fi
}

idle_days() {
  local fetched used last
  fetched="$(read_epoch "$1/librarian-last-fetch")"
  used="$(read_epoch "$1/librarian-last-used")"
  last=$(( fetched > used ? fetched : used ))
  echo $(( (now - last) / 86400 ))
}

cached_git_dirs() {
  [[ -d "$cache_root" ]] || return 0
  find "$cache_root" -path "$worktree_root" -prune -o -type d -name .git -prune -print |
    while IFS= read -r git_dir; do
      if [[ -f "$git_dir/librarian-last-fetch" ]]; then
        echo "$git_dir"
      fi
    done
}

list_checkouts() {
  cached_git_dirs | while IFS= read -r git_dir; do
    local path="${git_dir%/.git}"
    printf '%s\t%s\t%s\n' "$(idle_days "$git_dir")" "$(du -sh "$path" | cut -f1 | tr -d ' ')" "$path"
  done | sort -rn
}

has_local_changes() {
  local tree
  while IFS= read -r tree; do
    if [[ -n "$(git -C "$tree" status --porcelain 2>/dev/null)" ]]; then
      return 0
    fi
  done < <(git -C "$1" worktree list --porcelain | sed -n 's/^worktree //p')
  return 1
}

prune_checkouts() {
  local days="$1"
  cached_git_dirs | while IFS= read -r git_dir; do
    local path="${git_dir%/.git}"
    if (( $(idle_days "$git_dir") <= days )); then
      continue
    fi
    if has_local_changes "$path"; then
      echo "kept (local changes): $path" >&2
      continue
    fi
    rm -rf "$path" "$worktree_root/${path#"$cache_root"/}"
    echo "$path"
  done
  if [[ -d "$cache_root" ]]; then
    find "$cache_root" -mindepth 1 -type d -empty -delete
  fi
}

parse_repo() {
  local input="$1" rest first
  input="${input%%[?#]*}"

  case "$input" in
    git@*:*)
      host="${input#git@}"
      host="${host%%:*}"
      repo_path="${input#*:}"
      ;;
    *://*)
      rest="${input#*://}"
      host="${rest%%/*}"
      host="${host##*@}"
      host="${host%%:*}"
      repo_path="${rest#*/}"
      ;;
    */*)
      first="${input%%/*}"
      if [[ "$first" == *.* || "$first" == localhost ]]; then
        host="$first"
        repo_path="${input#*/}"
      else
        host="$default_host"
        repo_path="$input"
      fi
      ;;
    *)
      die "unsupported repository format: $1"
      ;;
  esac

  repo_path="${repo_path#/}"
  repo_path="${repo_path%/}"

  local parts kept="" count=0 part
  IFS='/' read -r -a parts <<< "$repo_path"
  for part in "${parts[@]}"; do
    if (( count >= 2 )); then
      case "$part" in
        -|tree|blob|pull|pulls|issues|commit|commits|actions|releases|compare|wiki|discussions|merge_requests)
          break
          ;;
      esac
    fi
    kept="${kept:+$kept/}$part"
    count=$(( count + 1 ))
  done
  repo_path="${kept%.git}"

  [[ "$host" =~ ^[A-Za-z0-9.-]+$ ]] || die "invalid host in: $1"
  [[ "$repo_path" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)+$ ]] || die "expected owner/repo in: $1"
  case "/$repo_path/" in
    */./*|*/../*) die "invalid repository path in: $1" ;;
  esac
}

fetched=0

update_checkout() {
  if ! git -C "$checkout" fetch --quiet --prune --tags --force origin >&2; then
    echo "warning: fetch failed, using the cached copy as is" >&2
    return 0
  fi
  echo "$now" > "$checkout/.git/librarian-last-fetch"
  fetched=1

  local branch upstream dirty
  branch="$(git -C "$checkout" symbolic-ref --short -q HEAD 2>/dev/null || true)"
  upstream="$(git -C "$checkout" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null || true)"
  dirty="$(git -C "$checkout" status --porcelain --untracked-files=no)"

  if [[ -z "$branch" || -z "$upstream" ]]; then
    return 0
  fi
  if [[ -n "$dirty" ]]; then
    echo "warning: local changes in $checkout, left at its current commit" >&2
    return 0
  fi
  if ! git -C "$checkout" merge --quiet --ff-only "$upstream" >/dev/null 2>&1; then
    echo "warning: $checkout has diverged from $upstream, left at its current commit" >&2
  fi
}

resolve_ref() {
  local candidate
  for candidate in "origin/$ref" "$ref"; do
    if git -C "$checkout" rev-parse --verify --quiet "$candidate^{commit}"; then
      return 0
    fi
  done
  return 1
}

repo_input=""
ref=""
refresh=0
mode="checkout"
prune_days=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --ref)
      [[ $# -ge 2 ]] || die "--ref expects a value"
      ref="$2"
      shift 2
      ;;
    --refresh)
      refresh=1
      shift
      ;;
    --list)
      mode="list"
      shift
      ;;
    --prune)
      [[ $# -ge 2 ]] || die "--prune expects a number of days"
      mode="prune"
      prune_days="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    -*)
      die "unknown option: $1"
      ;;
    *)
      [[ -z "$repo_input" ]] || die "unexpected argument: $1"
      repo_input="$1"
      shift
      ;;
  esac
done

[[ "$update_interval" =~ ^[0-9]+$ ]] || die "update interval must be a non-negative integer"

if [[ "$mode" == "list" ]]; then
  list_checkouts
  exit 0
fi

if [[ "$mode" == "prune" ]]; then
  [[ "$prune_days" =~ ^[0-9]+$ ]] || die "--prune expects a number of days"
  prune_checkouts "$prune_days"
  exit 0
fi

if [[ -z "$repo_input" ]]; then
  usage >&2
  exit 2
fi

if [[ -n "$ref" ]]; then
  [[ "$ref" =~ ^[A-Za-z0-9._/@+-]+$ && "$ref" != -* && "$ref" != *..* && "$ref" != "." ]] || die "invalid ref: $ref"
fi

host=""
repo_path=""
parse_repo "$repo_input"

checkout="$cache_root/$host/$repo_path"
origin_url="https://$host/$repo_path.git"

if [[ ! -d "$checkout/.git" ]]; then
  mkdir -p "$(dirname "$checkout")"
  git clone --quiet --filter=blob:none "$origin_url" "$checkout" >&2 || die "could not clone $origin_url" 3
  echo "$now" > "$checkout/.git/librarian-last-fetch"
  fetched=1
elif (( refresh == 1 || now - $(read_epoch "$checkout/.git/librarian-last-fetch") >= update_interval )); then
  update_checkout
fi

echo "$now" > "$checkout/.git/librarian-last-used"

if [[ -z "$ref" ]]; then
  printf '%s\n' "$checkout"
  exit 0
fi

commit="$(resolve_ref || true)"
if [[ -z "$commit" && "$fetched" -eq 0 ]]; then
  update_checkout
  commit="$(resolve_ref || true)"
fi
[[ -n "$commit" ]] || die "ref not found in $host/$repo_path: $ref" 3

worktree="$worktree_root/$host/$repo_path/${ref//\//-}"

if [[ -e "$worktree/.git" ]]; then
  if [[ "$(git -C "$worktree" rev-parse HEAD)" != "$commit" ]]; then
    git -C "$worktree" checkout --quiet --detach "$commit" >&2
  fi
else
  mkdir -p "$(dirname "$worktree")"
  git -C "$checkout" worktree prune
  git -C "$checkout" worktree add --quiet --detach "$worktree" "$commit" >&2
fi

printf '%s\n' "$worktree"
