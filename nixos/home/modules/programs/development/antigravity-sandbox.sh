shopt -s dotglob nullglob

home="${HOME%/}"
target="${AGY_SANDBOX_TARGET:?agy-sandbox: AGY_SANDBOX_TARGET unset}"

deny=()
add_deny() {
  local p="${1%/}"
  [ -n "$p" ] || return 0
  case "$p" in
    /*) deny+=("$p") ;;
  esac
}

while IFS= read -r line; do
  add_deny "$line"
done <<<"${AGY_SANDBOX_DENY:-}"

add_deny "${SSH_AUTH_SOCK:-}"

if [ -n "${KUBECONFIG:-}" ]; then
  while IFS= read -r line; do
    add_deny "$line"
  done < <(printf '%s' "$KUBECONFIG" | tr ':' '\n')
fi

allow=()
while IFS= read -r line; do
  [ -n "$line" ] && allow+=("${line%/}")
done <<<"${AGY_SANDBOX_ALLOW:-}"

args=(
  --die-with-parent
  --unsetenv SSH_AUTH_SOCK
  --setenv NIXOS_XDG_OPEN_USE_PORTAL 1
  --setenv BROWSER xdg-open
  --unshare-pid
  --unshare-ipc
  --unshare-uts
  --proc /proc
  --dev-bind /dev /dev
)

if [ -n "${AGY_ZELLIJ_MARKER:-}" ]; then
  args+=(--setenv AGY_ZELLIJ_MARKER "$AGY_ZELLIJ_MARKER")
fi

if [ "${AGY_SANDBOX_NET:-0}" = 1 ]; then
  args+=(--unshare-net)
fi

if [ -n "${AGY_SANDBOX_BUS_DIR:-}" ] && [ -n "${XDG_RUNTIME_DIR:-}" ]; then
  bus="$XDG_RUNTIME_DIR/$AGY_SANDBOX_BUS_DIR/bus"
  if [ ! -S "$bus" ] && [ -n "${AGY_SANDBOX_BUS_UNIT:-}" ]; then
    "${AGY_SANDBOX_SYSTEMCTL:-systemctl}" --user start "$AGY_SANDBOX_BUS_UNIT" >/dev/null 2>&1 || true
  fi
  if [ ! -S "$bus" ]; then
    printf 'agy-sandbox: %s is not running, so the session bus is cut off\n' \
      "${AGY_SANDBOX_BUS_UNIT:-the filtered bus}" >&2
  fi
  add_deny "$XDG_RUNTIME_DIR/bus"
  add_deny "$XDG_RUNTIME_DIR/systemd"
  add_deny "$XDG_RUNTIME_DIR/at-spi"
  args+=(--setenv DBUS_SESSION_BUS_ADDRESS "unix:path=$bus")
fi

keep=()
while IFS= read -r line; do
  [ -n "$line" ] && keep+=("$line")
done <<<"${AGY_SANDBOX_ENV_KEEP:-}"

is_kept() {
  local n="$1" k
  for k in "${keep[@]}"; do
    [ "$n" = "$k" ] && return 0
  done
  return 1
}

while IFS= read -r env_file; do
  [ -r "$env_file" ] || continue
  while IFS= read -r name; do
    is_kept "$name" || args+=(--unsetenv "$name")
  done < <(sed -n 's/^[[:space:]]*export[[:space:]]\{1,\}\([A-Za-z_][A-Za-z0-9_]*\).*/\1/p' "$env_file")
done <<<"${AGY_SANDBOX_ENV_FILES:-}"

is_denied() {
  local p="$1" d
  for d in "${deny[@]}"; do
    [ "$p" = "$d" ] && return 0
  done
  return 1
}

has_denied_descendant() {
  local p="$1" d
  for d in "${deny[@]}"; do
    case "$d" in
      "$p"/*) return 0 ;;
    esac
  done
  return 1
}

mask_path() {
  local p="$1"
  if [ -d "$p" ]; then
    args+=(--tmpfs "$p")
  elif [ -e "$p" ]; then
    args+=(--ro-bind /dev/null "$p")
  fi
}

bind_path() {
  local p="${1%/}" child target_link d
  [ -n "$p" ] || return 0
  is_denied "$p" && return 0
  if [ "$p" = "$home" ] && [ "${AGY_SANDBOX_FS:-0}" != 1 ]; then
    args+=(--bind "$p" "$p")
    for d in "${deny[@]}"; do
      case "$d" in
        "$p"/*) mask_path "$d" ;;
      esac
    done
    return 0
  fi
  if [ -L "$p" ]; then
    target_link=$(readlink "$p") || return 0
    args+=(--symlink "$target_link" "$p")
    return 0
  fi
  [ -e "$p" ] || return 0
  if [ -d "$p" ] && has_denied_descendant "$p"; then
    for child in "$p"/*; do
      bind_path "$child"
    done
    return 0
  fi
  args+=(--bind-try "$p" "$p")
}

for entry in /*; do
  case "$entry" in
    /proc | /dev) continue ;;
  esac
  if [ "${AGY_SANDBOX_FS:-0}" = 1 ]; then
    case "$entry" in
      /home | /root) continue ;;
    esac
  fi
  bind_path "$entry"
done

if [ "${AGY_SANDBOX_FS:-0}" = 1 ]; then
  args+=(--tmpfs "$home")
  bind_path "$PWD"
  bind_path "$home/.gemini"
  bind_path "$home/.config/antigravity"
  bind_path "$home/.agents"
  bind_path "$home/.claude/skills"
  bind_path "$home/.claude/CLAUDE.md"
  while IFS= read -r extra_bind; do
    [ -n "$extra_bind" ] && bind_path "$extra_bind"
  done <<<"${AGY_SANDBOX_EXTRA_BIND:-}"
  for entry in "${allow[@]}"; do
    bind_path "$entry"
  done
fi

agents_md="$home/.gemini/config/AGENTS.md"

render_context() {
  cat "$agents_md"
  printf '\n'
  cat "$context_sandbox"
  if [ "${AGY_SANDBOX_NET:-0}" = 1 ]; then
    cat "$context_sandbox_net"
  fi
  if [ "${AGY_SANDBOX_FS:-0}" = 1 ]; then
    cat "$context_sandbox_fs"
  fi
}

if [ -e "$agents_md" ] && [ -s "${context_sandbox:-}" ]; then
  args+=(--ro-bind-data 3 "$(readlink -f "$agents_md")")
  exec 3< <(render_context)
fi

if [ -n "${AGY_SANDBOX_MCP_JSON:-}" ]; then
  mcp_target="$home/.gemini/config/mcp_config.json"
  mkdir -p "$(dirname "$mcp_target")"
  [ -e "$mcp_target" ] || : >"$mcp_target"
  args+=(--ro-bind-data 4 "$(readlink -f "$mcp_target")")
  exec 4< <(printf '%s\n' "$AGY_SANDBOX_MCP_JSON")
fi

if [ -n "${AGY_SANDBOX_SKILLS_JSON:-}" ]; then
  skills_target="$home/.gemini/config/skills.json"
  mkdir -p "$(dirname "$skills_target")"
  [ -e "$skills_target" ] || : >"$skills_target"
  args+=(--ro-bind-data 5 "$(readlink -f "$skills_target")")
  exec 5< <(printf '%s\n' "$AGY_SANDBOX_SKILLS_JSON")
fi

exec bwrap "${args[@]}" "$target" "$@"
