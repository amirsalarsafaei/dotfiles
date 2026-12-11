input=$(cat)

jq_get() {
  printf '%s' "$input" | jq -r "$1" 2>/dev/null || printf '%s' "$2"
}

abbrev_path() {
  local input_path="$1" prefix="" body seg segs out i n joined
  case "$input_path" in
    /*)
      prefix="/"
      body="${input_path#/}"
      ;;
    *) body="$input_path" ;;
  esac
  IFS='/' read -ra segs <<< "$body"
  n=${#segs[@]}
  out=()
  for ((i = 0; i < n; i++)); do
    seg="${segs[i]}"
    [ -z "$seg" ] && continue
    if { [ "$i" -eq 0 ] && [ "$seg" = "~" ]; } || [ "$i" -eq $((n - 1)) ]; then
      out+=("$seg")
    else
      out+=("${seg:0:1}")
    fi
  done
  joined=$(IFS=/; printf '%s' "${out[*]}")
  printf '%s%s' "$prefix" "$joined"
}

pct_bar() {
  local pct_raw="$1" pct_int filled bar i
  pct_int="${pct_raw%%.*}"
  case "$pct_int" in *[!0-9]*) pct_int=0 ;; esac
  [ -z "$pct_int" ] && pct_int=0
  [ "$pct_int" -gt 100 ] && pct_int=100
  filled=$(( pct_int * 5 / 100 ))
  bar=""
  for ((i = 0; i < 5; i++)); do
    if [ "$i" -lt "$filled" ]; then bar="${bar}█"; else bar="${bar}░"; fi
  done
  printf '%s%d%%' "$bar" "$pct_int"
}

model=$(jq_get '.model.display_name // .model.id // ""' "")
cwd=$(jq_get '.workspace.current_dir // .cwd // ""' "")
transcript=$(jq_get '.transcript_path // ""' "")
cost=$(jq_get '.cost.total_cost_usd // 0' "0")
added=$(jq_get '.cost.total_lines_added // 0' "0")
removed=$(jq_get '.cost.total_lines_removed // 0' "0")
style=$(jq_get '.output_style.name // ""' "")
reported_ctx=$(jq_get '.context_window.context_window_size // (if .exceeds_200k_tokens then 1000000 else 200000 end)' "200000")
five_hour_pct=$(jq_get '.rate_limits.five_hour.used_percentage // empty' "")
seven_day_pct=$(jq_get '.rate_limits.seven_day.used_percentage // empty' "")

short_cwd=$(abbrev_path "${cwd/#$HOME/\~}")

branch=""
if [ -n "$cwd" ] && git -C "$cwd" rev-parse --git-dir >/dev/null 2>&1; then
  branch=$(git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null \
           || git -C "$cwd" rev-parse --short HEAD 2>/dev/null || true)
fi

now=$(date +'%H:%M %Z' 2>/dev/null || true)

ctx_tokens=0
if [ -n "$transcript" ] && [ -f "$transcript" ]; then
  usage=$( { tail -n 40 "$transcript" 2>/dev/null \
             | jq -c 'select(.message.usage != null) | .message.usage' 2>/dev/null \
             | tail -n 1; } || true )
  if [ -n "$usage" ]; then
    ctx_tokens=$(printf '%s' "$usage" | jq -r \
      '((.input_tokens // 0) + (.cache_read_input_tokens // 0) + (.cache_creation_input_tokens // 0))' \
      2>/dev/null || printf 0)
  fi
fi

max_ctx="${CLAUDE_CODE_MAX_CONTEXT_TOKENS:-$reported_ctx}"
case "$max_ctx" in
  *[!0-9]* | "") limit_label="200k" ;;
  *)
    if [ "$max_ctx" -ge 1000000 ]; then
      limit_label="1M"
    else
      limit_label="$((max_ctx / 1000))k"
    fi
    ;;
esac
ctx_k=$(( ctx_tokens / 1000 ))

usage_seg=""
[ -n "$five_hour_pct" ] && usage_seg="5h $(pct_bar "$five_hour_pct")"
if [ -n "$seven_day_pct" ]; then
  [ -n "$usage_seg" ] && usage_seg="$usage_seg  "
  usage_seg="${usage_seg}wk $(pct_bar "$seven_day_pct")"
fi

parts=()
[ -n "$model" ]     && parts+=("[$model]")
[ -n "$short_cwd" ] && parts+=("$short_cwd")
[ -n "$branch" ]    && parts+=("($branch)")
[ -n "$usage_seg" ] && parts+=("$usage_seg")
parts+=("ctx ${ctx_k}k/${limit_label}")
if [ "${CLAUDE_STATUSLINE_NO_CC_COST:-}" != "1" ] \
  && [ "$(printf '%s' "$input" | jq -r '(.cost.total_cost_usd // 0) > 0' 2>/dev/null)" = "true" ]; then
  parts+=("$(printf '$%.2f' "$cost")")
fi
if [ "$added" != "0" ] || [ "$removed" != "0" ]; then
  parts+=("+$added -$removed")
fi
[ -n "$style" ] && [ "$style" != "default" ] && parts+=("$style")

cfg_dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
caveman_level=""
caveman_suffix=""
if [ "${CLAUDE_CAVEMAN:-}" = 1 ]; then
  [ -f "$cfg_dir/.caveman-active" ] && caveman_level=$(cat "$cfg_dir/.caveman-active" 2>/dev/null || true)
  [ -f "$cfg_dir/.caveman-statusline-suffix" ] && caveman_suffix=$(cat "$cfg_dir/.caveman-statusline-suffix" 2>/dev/null || true)
fi
if [ -n "$caveman_level" ] && [ "$caveman_level" != "off" ]; then
  parts+=("🦴 $caveman_level")
fi
[ -n "$caveman_suffix" ] && parts+=("$caveman_suffix")

[ -n "$now" ] && parts+=("$now")

result=""
for p in "${parts[@]}"; do
  if [ -z "$result" ]; then result="$p"; else result="$result | $p"; fi
done
printf '%s\n' "$result"
