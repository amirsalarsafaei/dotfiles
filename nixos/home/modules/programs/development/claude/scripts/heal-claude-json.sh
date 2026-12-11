dir="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
plugins="$dir/plugins"

commit_json() {
  local file="$1" tmp="$2" fixes="$3"
  if [ -s "$tmp" ]; then
    mv -f "$tmp" "$file"
    printf 'heal-claude-json: re-rooted %s stale path(s) in %s\n' \
      "$(jq 'length' <<<"$fixes")" "$file" >&2
  else
    rm -f "$tmp"
  fi
}

known="$plugins/known_marketplaces.json"
if [ -s "$known" ] && jq -e 'type == "object"' "$known" >/dev/null 2>&1; then
  fixes='{}'
  while IFS=$'\t' read -r name loc; do
    if [ ! -e "$loc" ] && [ -d "$plugins/marketplaces/$name" ]; then
      fixes=$(jq -c --arg k "$name" --arg v "$plugins/marketplaces/$name" '. + {($k): $v}' <<<"$fixes")
    fi
  done < <(jq -r 'to_entries[]
    | select((.value.source.source // "") != "directory")
    | [.key, (.value.installLocation // "")] | @tsv' "$known")
  if [ "$fixes" != '{}' ]; then
    tmp=$(mktemp "$known.XXXXXX")
    jq --argjson f "$fixes" \
      'with_entries(if $f[.key] then .value.installLocation = $f[.key] else . end)' \
      "$known" >"$tmp" || true
    commit_json "$known" "$tmp" "$fixes"
  fi
fi

installed="$plugins/installed_plugins.json"
if [ -s "$installed" ] && jq -e '.plugins | type == "object"' "$installed" >/dev/null 2>&1; then
  fixes='{}'
  while IFS= read -r old; do
    rel="${old#*/plugins/cache/}"
    if [ ! -e "$old" ] && [ "$rel" != "$old" ] && [ -d "$plugins/cache/$rel" ]; then
      fixes=$(jq -c --arg k "$old" --arg v "$plugins/cache/$rel" '. + {($k): $v}' <<<"$fixes")
    fi
  done < <(jq -r '.plugins[][] | .installPath // empty' "$installed")
  if [ "$fixes" != '{}' ]; then
    tmp=$(mktemp "$installed.XXXXXX")
    jq --argjson f "$fixes" \
      '.plugins |= map_values(map(if $f[.installPath // ""] then .installPath = $f[.installPath] else . end))' \
      "$installed" >"$tmp" || true
    commit_json "$installed" "$tmp" "$fixes"
  fi
fi

target="$dir/.claude.json"

if [ -s "$target" ] && jq -e . "$target" >/dev/null 2>&1; then
  exit 0
fi

best=""
best_ts=0
for b in "$dir"/backups/.claude.json.backup.*; do
  [ -e "$b" ] || continue
  ts="${b##*.backup.}"
  case "$ts" in
    "" | *[!0-9]*) continue ;;
  esac
  if [ "$ts" -gt "$best_ts" ] && jq -e . "$b" >/dev/null 2>&1; then
    best="$b"
    best_ts="$ts"
  fi
done

if [ -n "$best" ]; then
  cp -f "$best" "$target"
  printf 'heal-claude-json: restored %s from %s\n' "$target" "$best" >&2
fi
