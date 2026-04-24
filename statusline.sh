#!/usr/bin/env bash
# Pure Status — Claude Code status line (Pure / p10k aesthetic)
#
# Order:
#   1. ~/path
#   2. branch ⌥worktree                            (omitted if neither)
#   3. model · effort                              (effort suffix only when set)
#   4. Session (date) [bar]  │  Week (date) [bar]  (omitted if both missing)
#   5. Ctx [bar]                                   (omitted if missing)

input=$(cat)

# --- Data ---
cwd=$(echo "$input"      | jq -r '.workspace.current_dir // .cwd // empty')
model=$(echo "$input"    | jq -r '.model.display_name // empty')
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
fh_pct=$(echo "$input"   | jq -r '.rate_limits.five_hour.used_percentage // empty')
fh_resets=$(echo "$input"| jq -r '.rate_limits.five_hour.resets_at // empty')
sd_pct=$(echo "$input"   | jq -r '.rate_limits.seven_day.used_percentage // empty')
sd_resets=$(echo "$input"| jq -r '.rate_limits.seven_day.resets_at // empty')
worktree=$(echo "$input" | jq -r '.workspace.git_worktree // empty')
effort=$(echo "$input"   | jq -r '.output_style.name // empty')
if [ -z "$effort" ] || [ "$effort" = "null" ]; then
  effort=$(echo "$input" | jq -r '.effort.level // empty')
fi
if [ -z "$effort" ] || [ "$effort" = "null" ]; then
  effort=$(echo "$input" | jq -r '.thinking.effort // empty')
fi
effort_lc=$(echo "$effort" | tr '[:upper:]' '[:lower:]')
if [ "$effort_lc" = "default" ] || [ "$effort_lc" = "null" ] || [ -z "$effort_lc" ]; then
  effort=""
fi

# --- Colors ---
r=$(printf '\033[0m')
dim=$(printf '\033[38;5;242m')
white=$(printf '\033[38;5;252m')
blue=$(printf '\033[38;5;75m')
cyan=$(printf '\033[38;5;80m')
green=$(printf '\033[38;5;114m')
yellow=$(printf '\033[38;5;221m')
red=$(printf '\033[38;5;203m')
orange=$(printf '\033[38;5;215m')
magenta=$(printf '\033[38;5;176m')

# --- Helpers ---
rate_color() {
  local v
  v=$(printf '%.0f' "$1")
  if [ "$v" -ge 75 ]; then printf '%s' "$red"
  elif [ "$v" -ge 50 ]; then printf '%s' "$orange"
  elif [ "$v" -ge 25 ]; then printf '%s' "$yellow"
  else printf '%s' "$green"; fi
}

progress_bar() {
  local pct
  pct=$(printf '%.0f' "$1")
  local clr="$2"
  local width=6
  local filled=$(( (pct * width + 50) / 100 ))
  [ "$filled" -gt "$width" ] && filled=$width
  [ "$filled" -lt 0 ] && filled=0
  local empty=$((width - filled))
  local bar=""
  local i
  for ((i=0; i<filled; i++)); do bar="${bar}█"; done
  for ((i=0; i<empty; i++)); do bar="${bar}░"; done
  printf '%s[%s%s%s %s%s%%%s]' "$dim" "$clr" "$bar" "$r" "$clr" "$pct" "$dim"
}

# Cross-platform unix-timestamp formatter (BSD on macOS, GNU on Linux)
fmt_ts() {
  local ts="$1" fmt="$2"
  date -r "$ts" "$fmt" 2>/dev/null || date -d "@$ts" "$fmt" 2>/dev/null
}

reset_label() {
  local ts="$1"
  [ -z "$ts" ] || [ "$ts" = "null" ] && return
  # Capital month, lowercase am/pm
  local out
  out=$(fmt_ts "$ts" "+%b %-d %-I:%M%p" | sed 's/AM$/am/; s/PM$/pm/')
  [ -n "$out" ] && printf '%s' "$out"
}

sep_major="  ${dim}│${r}  "
sep_minor="  ${dim}·${r}  "

# --- Line 1: directory ---
dir="~"
[ -n "$cwd" ] && dir="${cwd/#$HOME/~}"
line1="${white}${dir}${r}"

# --- Line 2: branch + worktree ---
branch=$(git --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
if [ -z "$branch" ] || [ "$branch" = "HEAD" ]; then
  sha=$(git --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  [ -n "$sha" ] && branch="@${sha}"
fi
line2=""
[ -n "$branch" ] && line2="${blue}${branch}${r}"
if [ -n "$worktree" ] && [ "$worktree" != "null" ]; then
  if [ -n "$line2" ]; then
    line2="${line2}  ${magenta}⌥${worktree}${r}"
  else
    line2="${magenta}⌥${worktree}${r}"
  fi
fi

# --- Session block ---
fh_block=""
if [ -n "$fh_pct" ]; then
  fc=$(rate_color "$fh_pct")
  fh_bar=$(progress_bar "$fh_pct" "$fc")
  fh_rl=$(reset_label "$fh_resets")
  if [ -n "$fh_rl" ]; then
    fh_block="${dim}Session${r} ${dim}(${fh_rl})${r} ${fh_bar}"
  else
    fh_block="${dim}Session${r} ${fh_bar}"
  fi
fi

# --- Week block ---
sd_block=""
if [ -n "$sd_pct" ]; then
  sc=$(rate_color "$sd_pct")
  sd_bar=$(progress_bar "$sd_pct" "$sc")
  sd_rl=$(reset_label "$sd_resets")
  if [ -n "$sd_rl" ]; then
    sd_block="${dim}Week${r} ${dim}(${sd_rl})${r} ${sd_bar}"
  else
    sd_block="${dim}Week${r} ${sd_bar}"
  fi
fi

line_session_week=""
if [ -n "$fh_block" ] && [ -n "$sd_block" ]; then
  line_session_week="${fh_block}${sep_major}${sd_block}"
elif [ -n "$fh_block" ]; then
  line_session_week="$fh_block"
elif [ -n "$sd_block" ]; then
  line_session_week="$sd_block"
fi

# --- Context line ---
line_ctx=""
if [ -n "$used_pct" ]; then
  ci=$(printf '%.0f' "$used_pct")
  if [ "$ci" -ge 80 ]; then cc="$red"
  elif [ "$ci" -ge 60 ]; then cc="$orange"
  elif [ "$ci" -ge 40 ]; then cc="$yellow"
  else cc="$green"; fi
  ctx_bar=$(progress_bar "$used_pct" "$cc")
  line_ctx="${dim}Ctx${r} ${ctx_bar}"
fi

# --- Model + effort ---
line_model=""
if [ -n "$model" ]; then
  full=$(echo "$model" | sed 's/ (1M context)//')
  line_model="${orange}${full}${r}"
  [ -n "$effort" ] && line_model="${line_model}${sep_minor}${cyan}${effort}${r}"
fi

# --- Render: path, branch, model, session│week, ctx ---
ordered=("$line1" "$line2" "$line_model" "$line_session_week" "$line_ctx")

out=""
for s in "${ordered[@]}"; do
  [ -z "$s" ] && continue
  if [ -z "$out" ]; then
    out="$s"
  else
    out="${out}"$'\n'"${s}"
  fi
done

printf '%s' "$out"
