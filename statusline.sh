#!/usr/bin/env bash

input=$(cat)

DIM=$'\033[2m'
RESET=$'\033[0m'
rgb() { printf '\033[38;2;%d;%d;%dm' "$1" "$2" "$3"; }
BLUE=$(rgb 130 170 255)
ORANGE=$(rgb 247 140 108)
MAGENTA=$(rgb 199 146 234)
TEAL=$(rgb 127 219 202)
GREEN=$(rgb 34 218 110)
PINK=$(rgb 255 134 154)
SEP="${DIM} • ${RESET}"

IFS=$'\x1f' read -r current_dir model effort ctx_size ctx_left five_used five_reset seven_used seven_reset <<< "$(
  printf '%s' "$input" | jq -r '[
    (.workspace.current_dir // .workspace.project_dir // ""),
    (.model.display_name // "?"),
    (.effort.level // ""),
    (.context_window.context_window_size // ""),
    (.context_window as $c
     | if $c.context_window_size == null or $c.current_usage == null then ""
       else [$c.context_window_size - (($c.current_usage.input_tokens // 0)
                                      + ($c.current_usage.cache_creation_input_tokens // 0)
                                      + ($c.current_usage.cache_read_input_tokens // 0)), 0] | max end),
    (.rate_limits.five_hour.used_percentage // "" | if type == "number" then floor else . end),
    (.rate_limits.five_hour.resets_at // "" | if type == "number" then floor else . end),
    (.rate_limits.seven_day.used_percentage // "" | if type == "number" then floor else . end),
    (.rate_limits.seven_day.resets_at // "" | if type == "number" then floor else . end)
  ] | map(tostring) | join("")'
)"

if [ -n "$current_dir" ]; then
  case "$current_dir" in
    "$HOME"/*) dir_str="~${current_dir#$HOME}" ;;
    "$HOME") dir_str="~" ;;
    *) dir_str="$current_dir" ;;
  esac
else
  dir_str="?"
fi

branch_str=""
[ -n "$current_dir" ] && branch_str=$(git -C "$current_dir" branch --show-current 2>/dev/null)

if [ -n "$effort" ]; then
  model="${model} (${effort})"
fi

fmt_tokens() {
  local n="$1"
  if [ "$n" -ge 1000000 ]; then
    local m=$(( n / 1000000 )) d=$(( n % 1000000 / 100000 ))
    if [ "$d" -eq 0 ]; then printf '%sM' "$m"; else printf '%s.%sM' "$m" "$d"; fi
  elif [ "$n" -ge 1000 ]; then
    printf '%sk' "$(( n / 1000 ))"
  else
    printf '%s' "$n"
  fi
}

if [ -n "$ctx_left" ]; then
  ctx_str="Context $(fmt_tokens "$ctx_left") left"
elif [ -n "$ctx_size" ]; then
  ctx_str="Context $(fmt_tokens "$ctx_size")"
else
  ctx_str=""
fi

CACHE="$HOME/.claude/.statusline-ratelimits"
if [ -n "$five_used" ] || [ -n "$seven_used" ]; then
  if [ -z "$five_used" ] || [ -z "$seven_used" ]; then
    [ -r "$CACHE" ] && IFS=' ' read -r c5u c5r c7u c7r < "$CACHE"
  fi
  [ -z "$five_used" ] && five_used="${c5u:-}" && five_reset="${c5r:-}"
  [ -z "$seven_used" ] && seven_used="${c7u:-}" && seven_reset="${c7r:-}"
  printf '%s %s %s %s\n' "${five_used:--}" "${five_reset:--}" "${seven_used:--}" "${seven_reset:--}" \
    > "$CACHE.$$" && mv -f "$CACHE.$$" "$CACHE"
elif [ -r "$CACHE" ]; then
  IFS=' ' read -r five_used five_reset seven_used seven_reset < "$CACHE"
fi
now=$(date +%s)
for v in five_used five_reset seven_used seven_reset; do
  [ "${!v}" = "-" ] && printf -v "$v" '%s' ""
done
[ -n "$five_used" ] && [ -n "$five_reset" ] && [ "$five_reset" -le "$now" ] && five_used=0
[ -n "$seven_used" ] && [ -n "$seven_reset" ] && [ "$seven_reset" -le "$now" ] && seven_used=0

render_bar() {
  local pct="$1" width=10
  local filled=$(( pct * width / 100 ))
  [ "$filled" -gt "$width" ] && filled=$width
  [ "$filled" -lt 0 ] && filled=0
  local empty=$(( width - filled ))
  local bar=""
  local i
  for (( i = 0; i < filled; i++ )); do bar="${bar}█"; done
  for (( i = 0; i < empty; i++ )); do bar="${bar}░"; done
  printf '%s' "$bar"
}

fmt_window() {
  local label="$1" used_int="$2"
  local bar
  if [ -z "$used_int" ]; then
    printf '%s [%s] --%%' "$label" "$(render_bar 0)"
    return
  fi
  bar=$(render_bar "$used_int")
  printf '%s [%s] %s%%' "$label" "$bar" "$used_int"
}

segments=("${BLUE}${dir_str}${RESET}")
[ -n "$branch_str" ] && segments+=("${ORANGE}${branch_str}${RESET}")
segments+=(
  "${MAGENTA}${model}${RESET}"
)
[ -n "$ctx_str" ] && segments+=("${TEAL}${ctx_str}${RESET}")
segments+=(
  "${GREEN}$(fmt_window "Session" "$five_used")${RESET}"
  "${PINK}$(fmt_window "Weekly" "$seven_used")${RESET}"
)

out=""
for i in "${!segments[@]}"; do
  [ "$i" -gt 0 ] && out="${out}${SEP}"
  out="${out}${segments[$i]}"
done
printf '%s' "$out"
