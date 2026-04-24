#!/usr/bin/env bash
# Claude Code statusLine — dir branch | model | ctx XX% | <reset> · <remaining>% | <reset> · <remaining>%

input=$(cat)

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
raw_model=$(echo "$input" | jq -r '.model.display_name // empty')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')
five_hr=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
five_hr_resets=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
seven_day=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
seven_day_resets=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')

# Dir: basename of cwd
if [ -n "$cwd" ]; then
  dir=$(basename "$cwd")
else
  dir=$(basename "$(pwd)")
fi

# Git: branch + dirty marker
git_part=""
if git -C "${cwd:-$(pwd)}" rev-parse --git-dir > /dev/null 2>&1; then
  branch=$(git -C "${cwd:-$(pwd)}" symbolic-ref --short HEAD 2>/dev/null \
           || git -C "${cwd:-$(pwd)}" rev-parse --short HEAD 2>/dev/null)
  if [ -n "$branch" ]; then
    dirty=$(git -C "${cwd:-$(pwd)}" --no-optional-locks status --porcelain 2>/dev/null)
    if [ -n "$dirty" ]; then
      git_part=" $(printf '\033[35m')${branch}*$(printf '\033[0m')"
    else
      git_part=" $(printf '\033[32m')${branch}$(printf '\033[0m')"
    fi
  fi
fi

# Model: normalize "Claude Opus 4.7 (1M context)" → "Opus 4.7 (1M)"
model_part=""
if [ -n "$raw_model" ]; then
  model=$(echo "$raw_model" \
    | sed 's/^Claude //' \
    | sed 's/(1M context)/(1M)/' \
    | sed 's/(200K context)/(200K)/' \
    | sed 's/ context)/)/g')
  model_part=" | $(printf '\033[34m')${model}$(printf '\033[0m')"
fi

# Context bar (semantic: remaining — high = healthy)
ctx_part=""
if [ -n "$remaining" ]; then
  pct=$(printf '%.0f' "$remaining")
  if [ "$pct" -le 20 ]; then
    ctx_color=$(printf '\033[31m')
  elif [ "$pct" -le 50 ]; then
    ctx_color=$(printf '\033[33m')
  else
    ctx_color=$(printf '\033[32m')
  fi
  ctx_part=" | ${ctx_color}ctx ${pct}%$(printf '\033[0m')"
fi

# Rate limit colour helper (pct = remaining): green >40, yellow 15-40, red <=15
_rl_color() {
  local pct=$1
  if [ "$pct" -le 15 ]; then
    printf '\033[31m'
  elif [ "$pct" -le 40 ]; then
    printf '\033[33m'
  else
    printf '\033[32m'
  fi
}

# Reset time helper — "2h 34m" / "34m" / "5d 12h" / "12h"
# $1 = resets_at epoch, $2 = "hm" (hours+minutes) or "dh" (days+hours)
_reset_str() {
  local resets_at=$1
  local fmt=$2
  [ -z "$resets_at" ] && return
  local now
  now=$(date +%s)
  local delta=$(( resets_at - now ))
  if [ "$delta" -le 0 ]; then
    return
  fi
  if [ "$fmt" = "hm" ]; then
    local hrs=$(( delta / 3600 ))
    local mins=$(( (delta % 3600) / 60 ))
    if [ "$hrs" -gt 0 ]; then
      printf '%dh %dm' "$hrs" "$mins"
    else
      printf '%dm' "$mins"
    fi
  elif [ "$fmt" = "dh" ]; then
    local days=$(( delta / 86400 ))
    local hrs=$(( (delta % 86400) / 3600 ))
    if [ "$days" -gt 0 ]; then
      printf '%dd %dh' "$days" "$hrs"
    else
      printf '%dh' "$hrs"
    fi
  fi
}

# 5-hour session limit — format: "2h 33m · 76%" (fallback "76%" when resets_at missing/past)
session_part=""
if [ -n "$five_hr" ]; then
  used=$(printf '%.0f' "$five_hr")
  remaining=$(( 100 - used ))
  reset_str=$(_reset_str "$five_hr_resets" "hm")
  if [ -n "$reset_str" ]; then
    session_part=" | $(_rl_color "$remaining")${reset_str} · ${remaining}%$(printf '\033[0m')"
  else
    session_part=" | $(_rl_color "$remaining")${remaining}%$(printf '\033[0m')"
  fi
fi

# 7-day weekly limit — format: "5d 12h · 59%" (fallback "59%" when resets_at missing/past)
week_part=""
if [ -n "$seven_day" ]; then
  used=$(printf '%.0f' "$seven_day")
  remaining=$(( 100 - used ))
  reset_str=$(_reset_str "$seven_day_resets" "dh")
  if [ -n "$reset_str" ]; then
    week_part=" | $(_rl_color "$remaining")${reset_str} · ${remaining}%$(printf '\033[0m')"
  else
    week_part=" | $(_rl_color "$remaining")${remaining}%$(printf '\033[0m')"
  fi
fi

printf "$(printf '\033[34m')%s$(printf '\033[0m')%s%s%s%s%s" \
  "$dir" "$git_part" "$model_part" "$ctx_part" "$session_part" "$week_part"
