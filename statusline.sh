#!/usr/bin/env bash
#Pure Statusline — Claude Code status line (Pure / p10k aesthetic, dotted bars)
#https://github.com/itsowaisiqbal/claude-pure-statusline  ·  v1.0.0
#Lines:
#  1. ~/path
#  2. repo: name  ·  ⎇ branch  ·  +N/-N          (edits alone when no repo; omitted if neither)
#  3. model    Fable 5  ·  ● xhigh  ·  ⚡ fast    (fast badge only when fast mode is on)
#  4. tokens   in 106k  ·  out 2.1k  ·  $7.93  ·  1h 24m
#  5. context  ●●●○○○○○○○  34%  used/size
#  6. current  ●●●●●●○○○○  58%  ↻ 11:59am        (time-only when reset is today)
#  7. weekly   ●●●○○○○○○○  32%  ↻ Apr 24 12:59am
#  8. fable    ●○○○○○○○○○  4%   ↻ Jul 10 3:00am  (per-model weekly caps, API only)
#  9. extra    ●○○○○○○○○○  11%  $5.61/$50.00  ·  $42.13 credits
# 10. account  organization  ·  Max 20x  ·  credits $X
# 11. session  <full conversation uuid>
#
#Rows whose data hasn't arrived yet (new session) render as dim placeholder
#bars with … so the layout stays stable instead of rows popping in later.
#Works across all CLAUDE_CONFIG_DIR profiles: account info is read from the
#active profile's .claude.json ($CLAUDE_CONFIG_DIR/.claude.json when set,
#else ~/.claude.json — claude relocates the config file when the var is set).
#The fable/extra rows come from api.anthropic.com/api/oauth/usage and
#…/organizations/<org>/prepaid/credits (what /usage uses), authed with the
#profile's keychain token and cached 10 min — none of it is stored locally.

input=$(cat)

#--- Data (one jq call → delimited record, split into shell vars) ---
#Effort fallback chain: /effort setting → thinking effort → output style name.
#Uses ASCII Unit Separator (\x1f) as the field delimiter, NOT tab. With
#whitespace IFS, bash collapses runs of the delimiter into one — which
#silently drops empty fields and shifts every subsequent value left,
#producing phantom "full/red" rows when the session starts with some
#rate-limit/context fields unpopulated.
IFS=$'\x1f' read -r \
  cwd model used_pct ctx_size \
  fh_pct fh_resets sd_pct sd_resets \
  session_id effort cost_usd lines_add lines_del \
  fast_mode api_dur tok_in tok_out dur_ms \
  < <(printf '%s' "$input" | jq -r '[
    (.workspace.current_dir // .cwd // ""),
    (.model.display_name // ""),
    (.context_window.used_percentage // ""),
    (.context_window.context_window_size // ""),
    (.rate_limits.five_hour.used_percentage // ""),
    (.rate_limits.five_hour.resets_at // ""),
    (.rate_limits.seven_day.used_percentage // ""),
    (.rate_limits.seven_day.resets_at // ""),
    (.session_id // ""),
    (.effort.level // .thinking.effort // .output_style.name // ""),
    (.cost.total_cost_usd // ""),
    (.cost.total_lines_added // ""),
    (.cost.total_lines_removed // ""),
    (.fast_mode // false | tostring),
    (.cost.total_api_duration_ms // ""),
    (.context_window.total_input_tokens // ""),
    (.context_window.total_output_tokens // ""),
    (.cost.total_duration_ms // "")
  ] | join("\u001f")')

effort_lc=$(printf '%s' "$effort" | tr '[:upper:]' '[:lower:]')
#"default" output style isn't a real effort — suppress it.
if [ "$effort_lc" = "default" ] || [ -z "$effort_lc" ]; then
  effort=""
fi

#--- Account / subscription / credits (from the active profile's config) ---
#Full jq parse of .claude.json (a few hundred KB, ~10ms) on every render;
#add an mtime cache here if it ever grows enough to matter.
cfg_json="${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
email="" org_name="" org_type="" tier="" extra_usage="" credit_avail="" credit_amt=""
if [ -f "$cfg_json" ]; then
  IFS=$'\x1f' read -r email org_name org_type tier extra_usage credit_avail credit_amt \
    < <(jq -r '
      (.oauthAccount // {}) as $oa |
      ($oa.organizationUuid // "") as $org |
      ((.overageCreditGrantCache // {})[$org].info // {}) as $g |
      [ ($oa.emailAddress // ""),
        ($oa.organizationName // ""),
        ($oa.organizationType // ""),
        ($oa.organizationRateLimitTier // $oa.userRateLimitTier // ""),
        ($oa.hasExtraUsageEnabled // false | tostring),
        ($g.available // false | tostring),
        ($g.amount_minor_units // "")
      ] | join("\u001f")' "$cfg_json" 2>/dev/null)
fi

#Human label for organizationType; unknown values pass through verbatim.
case "$org_type" in
  claude_max)        sub="Max" ;;
  claude_pro)        sub="Pro" ;;
  claude_team)       sub="Team" ;;
  claude_enterprise) sub="Enterprise" ;;
  console|api)       sub="API" ;;
  *)                 sub="$org_type" ;;
esac
#Tier multiplier suffix: default_claude_max_20x → 20x
tier_x=$(printf '%s' "$tier" | sed -n 's/.*_\([0-9][0-9]*x\)$/\1/p')
[ -n "$tier_x" ] && sub="${sub:+$sub }$tier_x"

#--- Colors ---
r=$(printf '\033[0m')
dim=$(printf '\033[38;5;240m')
white=$(printf '\033[38;5;252m')
blue=$(printf '\033[38;5;75m')
cyan=$(printf '\033[38;5;80m')
green=$(printf '\033[38;5;114m')
yellow=$(printf '\033[38;5;221m')
red=$(printf '\033[38;5;203m')
orange=$(printf '\033[38;5;215m')
magenta=$(printf '\033[38;5;176m')

#--- Helpers ---
#True when $1 is a real number (int or decimal). Used to gate rows during
#session startup, when Claude Code may send partial/stale payloads before
#the rate-limit and context-window fields have loaded.
is_num() {
  case "$1" in
    ''|null) return 1 ;;
    *[!0-9.]*) return 1 ;;
    *) return 0 ;;
  esac
}

rate_color() {
  local v
  v=$(printf '%.0f' "$1")
  if [ "$v" -ge 85 ]; then printf '%s' "$red"
  elif [ "$v" -ge 60 ]; then printf '%s' "$orange"
  elif [ "$v" -ge 35 ]; then printf '%s' "$yellow"
  else printf '%s' "$green"; fi
}

#Dotted bar: 10 dots, filled ● in colour, empty ○ dim
dot_bar() {
  local pct clr width=10 filled empty bar i
  pct=$(printf '%.0f' "$1")
  clr="$2"
  filled=$(( (pct * width + 50) / 100 ))
  [ "$filled" -gt "$width" ] && filled=$width
  [ "$filled" -lt 0 ] && filled=0
  empty=$((width - filled))
  bar="${clr}"
  for ((i=0; i<filled; i++)); do bar="${bar}●"; done
  bar="${bar}${dim}"
  for ((i=0; i<empty; i++)); do bar="${bar}○"; done
  bar="${bar}${r}"
  printf '%s' "$bar"
}

#Format an integer token count as "Nk" or "N.NM"
fmt_tokens() {
  local n="$1"
  if [ -z "$n" ] || [ "$n" -le 0 ] 2>/dev/null; then
    printf '0'
  elif [ "$n" -lt 1000 ]; then
    printf '%d' "$n"
  elif [ "$n" -lt 1000000 ]; then
    printf '%dk' "$((n / 1000))"
  else
    awk -v n="$n" 'BEGIN{printf "%.1fM", n/1000000}'
  fi
}

#Format milliseconds as compact duration: 42s / 24m / 1h 24m
fmt_dur() {
  local s=$(( ${1%.*} / 1000 ))
  if [ "$s" -lt 60 ]; then printf '%ds' "$s"
  elif [ "$s" -lt 3600 ]; then printf '%dm' "$((s / 60))"
  else printf '%dh %dm' "$((s / 3600))" "$(((s % 3600) / 60))"; fi
}

#Dim placeholder row for a metric that hasn't loaded yet (new session):
#keeps the layout stable instead of rows popping in later.
pending_row() {
  printf '%s%s  %s  …%s' "$dim" "$(printf '%-7s' "$1")" "$(dot_bar 0 "$dim")" "$r"
}

#Cross-platform unix-ts formatter (BSD on macOS, GNU on Linux)
fmt_ts() {
  local ts="$1" fmt="$2"
  date -r "$ts" "$fmt" 2>/dev/null || date -d "@$ts" "$fmt" 2>/dev/null
}

#Reset label: time-only when today, else "Mon D h:mmpm"
reset_label() {
  local ts="$1"
  [ -z "$ts" ] || [ "$ts" = "null" ] && return
  local ts_date today fmt out
  ts_date=$(fmt_ts "$ts" "+%Y-%m-%d")
  today=$(date "+%Y-%m-%d")
  if [ "$ts_date" = "$today" ]; then
    fmt="+%-I:%M%p"
  else
    fmt="+%b %-d %-I:%M%p"
  fi
  out=$(fmt_ts "$ts" "$fmt" | sed 's/AM$/am/; s/PM$/pm/')
  [ -n "$out" ] && printf '%s' "$out"
}

#Render: "label  bar  pct%  ↻ reset"
usage_row() {
  local label="$1" pct="$2" reset_ts="$3"
  local clr bar pct_int padded reset_part=""
  clr=$(rate_color "$pct")
  bar=$(dot_bar "$pct" "$clr")
  pct_int=$(printf '%.0f' "$pct")
  padded=$(printf '%-7s' "$label")
  if [ -n "$reset_ts" ]; then
    local rl
    rl=$(reset_label "$reset_ts")
    [ -n "$rl" ] && reset_part="  ${dim}↻ ${rl}${r}"
  fi
  printf '%s%s%s  %s  %s%s%%%s%s' \
    "$dim" "$padded" "$r" \
    "$bar" \
    "$clr" "$pct_int" "$r" \
    "$reset_part"
}

#--- Line: path ---
dir="~"
[ -n "$cwd" ] && dir="${cwd/#$HOME/~}"
line_path="${white}${dir}${r}"

#--- Line: repo: name · ⎇ branch · +N/-N  (edits alone when not in a repo) ---
repo_name=$(git --no-optional-locks rev-parse --show-toplevel 2>/dev/null)
repo_name="${repo_name##*/}"
branch=$(git --no-optional-locks rev-parse --abbrev-ref HEAD 2>/dev/null)
if [ -z "$branch" ] || [ "$branch" = "HEAD" ]; then
  sha=$(git --no-optional-locks rev-parse --short HEAD 2>/dev/null)
  [ -n "$sha" ] && branch="@${sha}"
fi
edits=""
if is_num "$lines_add" && is_num "$lines_del" && [ $((lines_add + lines_del)) -gt 0 ]; then
  edits="${green}+${lines_add}${r}${dim}/${r}${red}-${lines_del}${r}"
fi
line_repo=""
if [ -n "$repo_name" ] || [ -n "$branch" ]; then
  line_repo="${dim}repo:${r} ${white}${repo_name}${r}"
  [ -n "$branch" ] && line_repo="${line_repo}  ${dim}·${r}  ${blue}⎇ ${branch}${r}"
  [ -n "$edits" ] && line_repo="${line_repo}  ${dim}·${r}  ${edits}"
else
  line_repo="$edits"
fi

#--- Line: model · ● effort · ⚡ fast ---
line_model=""
if [ -n "$model" ]; then
  full=$(echo "$model" | sed 's/ (1M context)//')
  line_model="${dim}$(printf '%-7s' model)${r}  ${orange}${full}${r}"
  if [ -n "$effort" ]; then
    #5-level effort gradient: low → medium → high → xhigh → max.
    #Display text is always the raw payload value, so new levels still show
    #(they just get the neutral colour until added here).
    case "$effort_lc" in
      low|minimum|min)        eff_clr="$green" ;;
      medium|normal)          eff_clr="$yellow" ;;
      high)                   eff_clr="$orange" ;;
      xhigh|extra-high|extra) eff_clr="$red" ;;
      max|maximum|ultra)      eff_clr="$magenta" ;;
      *)                      eff_clr="$cyan" ;;
    esac
    line_model="${line_model}  ${dim}·${r}  ${eff_clr}●${r} ${dim}${effort}${r}"
  fi
  [ "$fast_mode" = "true" ] && line_model="${line_model}  ${dim}·${r}  ${yellow}⚡ fast${r}"
fi

#--- Line: tokens  in · out · session cost · duration (updates live) ---
line_tokens="${dim}$(printf '%-7s' tokens)  …${r}"
if is_num "$tok_in" && [ "${tok_in%.*}" -gt 0 ]; then
  in_str=$(fmt_tokens "${tok_in%.*}")
  out_str=$(fmt_tokens "${tok_out%.*}")
  line_tokens="${dim}$(printf '%-7s' tokens)${r}  ${dim}in${r} ${white}${in_str}${r}  ${dim}·  out${r} ${white}${out_str}${r}"
  if is_num "$cost_usd"; then
    cost_str=$(awk -v c="$cost_usd" 'BEGIN{printf "%.2f", c}')
    line_tokens="${line_tokens}  ${dim}·${r}  ${white}\$${cost_str}${r}"
  fi
  if is_num "$dur_ms" && [ "${dur_ms%.*}" -gt 0 ]; then
    line_tokens="${line_tokens}  ${dim}·  $(fmt_dur "$dur_ms")${r}"
  fi
fi

#--- Usage rows ---
#Each row is gated by BOTH its percentage AND its companion field (size or
#resets_at). Rate-limit rows are additionally gated on this session having
#actually completed an API call (total_api_duration_ms > 0): at startup
#Claude Code replays cached rate-limit data — potentially stale or from a
#different profile — which is what showed "current 100%" on new sessions.
#A resets_at already in the past is likewise stale and dropped. Rows still
#waiting on data render as dim placeholder bars so the layout never jumps.
now_ts=$(date +%s)
had_api_call=0
if is_num "$api_dur" && [ "${api_dur%.*}" -gt 0 ]; then
  had_api_call=1
fi

line_ctx=$(pending_row "context")
if is_num "$used_pct" && is_num "$ctx_size" && [ "$ctx_size" -gt 0 ]; then
  line_ctx=$(usage_row "context" "$used_pct" "")
  used_tokens=$(awk -v p="$used_pct" -v s="$ctx_size" 'BEGIN{printf "%d", p*s/100}')
  used_str=$(fmt_tokens "$used_tokens")
  size_str=$(fmt_tokens "$ctx_size")
  line_ctx="${line_ctx}  ${dim}${used_str}/${size_str}${r}"
fi

line_current=$(pending_row "current")
if [ "$had_api_call" = 1 ] && is_num "$fh_pct" && is_num "$fh_resets" && [ "${fh_resets%.*}" -gt "$now_ts" ]; then
  line_current=$(usage_row "current" "$fh_pct" "$fh_resets")
fi

line_weekly=$(pending_row "weekly")
if [ "$had_api_call" = 1 ] && is_num "$sd_pct" && is_num "$sd_resets" && [ "${sd_resets%.*}" -gt "$now_ts" ]; then
  line_weekly=$(usage_row "weekly" "$sd_pct" "$sd_resets")
fi

#--- API-cached data: per-model weekly caps, extra usage, prepaid wallet ---
#Fetched for every profile from oauth/usage + prepaid/credits with the
#profile's keychain token (service suffixed with sha256[0:8] of
#CLAUDE_CONFIG_DIR when set), cached 10 min. Refresh runs detached in the
#background so a render never blocks on the network; rows show the previous
#snapshot meanwhile. First keychain read per profile pops a macOS prompt —
#choose "Always Allow".
cfg_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
usage_cache="$cfg_dir/cache/statusline-usage.json"
cache_age=999999
if [ -f "$usage_cache" ]; then
  mtime=$(stat -f %m "$usage_cache" 2>/dev/null || stat -c %Y "$usage_cache" 2>/dev/null)
  is_num "$mtime" && cache_age=$(( now_ts - mtime ))
fi
if [ "$cache_age" -gt 600 ]; then
  mkdir -p "$cfg_dir/cache" 2>/dev/null
  touch "$usage_cache" 2>/dev/null #bump mtime so concurrent renders don't stampede
  (
    tok=""
    #macOS: token lives in the keychain, service scoped per config dir
    if command -v security >/dev/null 2>&1; then
      svc="Claude Code-credentials"
      [ -n "$CLAUDE_CONFIG_DIR" ] && svc="$svc-$(printf '%s' "$CLAUDE_CONFIG_DIR" | shasum -a 256 | cut -c1-8)"
      tok=$(security find-generic-password -s "$svc" -a "$USER" -w 2>/dev/null \
        | jq -r '.claudeAiOauth.accessToken // empty')
    fi
    #Linux/WSL: token lives in <config-dir>/.credentials.json
    if [ -z "$tok" ] && [ -f "$cfg_dir/.credentials.json" ]; then
      tok=$(jq -r '.claudeAiOauth.accessToken // empty' "$cfg_dir/.credentials.json" 2>/dev/null)
    fi
    if [ -n "$tok" ]; then
      u=$(curl -s --max-time 4 "https://api.anthropic.com/api/oauth/usage" \
        -H "Authorization: Bearer $tok" -H "anthropic-beta: oauth-2025-04-20")
      if [ -n "$u" ]; then
        #prepaid wallet (the "credits available" figure on claude.ai) lives on
        #a separate endpoint from the usage meters
        org=$(jq -r '.oauthAccount.organizationUuid // empty' "$cfg_json" 2>/dev/null)
        p="null"
        if [ -n "$org" ]; then
          p=$(curl -s --max-time 4 "https://api.anthropic.com/api/oauth/organizations/$org/prepaid/credits" \
            -H "Authorization: Bearer $tok" -H "anthropic-beta: oauth-2025-04-20")
          [ -n "$p" ] || p="null"
        fi
        printf '%s' "$u" | jq -c --argjson p "$p" '{usage: ., prepaid: $p}' \
          > "$usage_cache.tmp" 2>/dev/null && mv "$usage_cache.tmp" "$usage_cache"
      fi
    fi
  ) </dev/null >/dev/null 2>&1 &
fi

#--- Lines: per-model weekly caps (e.g. fable) from the API cache ---
line_scoped=""
if [ -s "$usage_cache" ]; then
  while IFS=$'\x1f' read -r sc_name sc_pct sc_reset; do
    { [ -n "$sc_name" ] && is_num "$sc_pct"; } || continue
    if is_num "$sc_reset" && [ "${sc_reset%.*}" -le "$now_ts" ]; then continue; fi
    row=$(usage_row "${sc_name:0:7}" "$sc_pct" "$sc_reset")
    line_scoped="${line_scoped:+${line_scoped}
}${row}"
  done < <(jq -r '((.usage // .).limits // [])[] |
      select(.kind == "weekly_scoped") |
      [ (.scope.model.display_name // "model" | ascii_downcase),
        (.percent // ""),
        (try ((.resets_at // "") | sub("[.][0-9]+"; "") | sub("[+]00:00$"; "Z") | fromdateiso8601) catch "")
      ] | join("\u001f")' "$usage_cache" 2>/dev/null)
fi

#--- Line: extra  ●bar %  $used/$limit · wallet credits ---
line_extra=""
if [ "$extra_usage" = "true" ]; then
  line_extra=$(pending_row "extra")
  if [ -s "$usage_cache" ]; then
    #(.usage // .) keeps compatibility with the older raw-response cache format
    IFS=$'\x1f' read -r eu_pct eu_used eu_limit eu_dp wallet_cents \
      < <(jq -r '(.usage // .) as $u |
          (($u.extra_usage // {}) | select(.is_enabled == true)) as $e |
          [ ($e.utilization // (if ($e.monthly_limit // 0) > 0 then (($e.used_credits // 0) * 100 / $e.monthly_limit) else "" end)), ($e.used_credits // ""),
            ($e.monthly_limit // ""), ($e.decimal_places // 2),
            (.prepaid.amount // "")
          ] | join("\u001f")' "$usage_cache" 2>/dev/null)
    if is_num "$eu_pct" && is_num "$eu_used" && is_num "$eu_limit"; then
      eu_str=$(awk -v u="$eu_used" -v l="$eu_limit" -v d="$eu_dp" \
        'BEGIN{f=10^d; printf "$%.2f/$%.2f", u/f, l/f}')
      line_extra="$(usage_row "extra" "$eu_pct" "")  ${dim}${eu_str}${r}"
      #prepaid wallet ("credits available" on claude.ai) — cents
      if is_num "$wallet_cents"; then
        wallet_usd=$(awk -v a="$wallet_cents" 'BEGIN{printf "%.2f", a/100}')
        line_extra="${line_extra}  ${dim}·${r}  ${green}\$${wallet_usd} credits${r}"
      fi
    fi
  fi
fi

#--- Line: account  organization · plan · credits ---
line_account=""
if [ -n "$org_name" ] || [ -n "$email" ]; then
  line_account="${dim}$(printf '%-7s' account)${r}  ${cyan}${org_name:-$email}${r}"
  [ -n "$sub" ] && line_account="${line_account}  ${dim}·${r}  ${magenta}${sub}${r}"
  if [ "$credit_avail" = "true" ] && is_num "$credit_amt" && [ "${credit_amt%.*}" -gt 0 ]; then
    credit_usd=$(awk -v a="$credit_amt" 'BEGIN{printf "%.2f", a/100}')
    line_account="${line_account}  ${dim}·${r}  ${green}credits \$${credit_usd}${r}"
  fi
elif [ -f "$cfg_json" ] || [ -n "$CLAUDE_CONFIG_DIR" ]; then
  line_account="${dim}account  not logged in${r}"
fi

#--- Line: session  <full uuid> ---
line_session=""
if [ -n "$session_id" ]; then
  line_session="${dim}$(printf '%-7s' session)${r}  ${white}${session_id}${r}"
fi

#--- Render in order ---
ordered=("$line_path" "$line_repo" "$line_model" "$line_tokens" "$line_ctx" "$line_current" "$line_weekly" "$line_scoped" "$line_extra" "$line_account" "$line_session")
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
