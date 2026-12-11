usage() {
  cat <<EOF
ntfy - send a push notification via ntfy

Usage: ntfy [options] [message...]
       echo "message" | ntfy [options]

Options:
  -t, --topic TOPIC     Topic to publish to (default: ${NTFY_DEFAULT_TOPIC}, or \$NTFY_TOPIC)
  -T, --title TITLE     Notification title
  -p, --priority PRIO   min|low|default|high|max (or 1-5)
  -g, --tags TAGS       Comma-separated tags/emoji shortcodes
  -c, --click URL       URL to open when the notification is tapped
  -a, --attach URL      URL of a file to attach
  -n, --filename NAME   Filename for the attachment (with -a)
  -i, --icon URL        URL of an icon to display
  -A, --action ACTION   Action button, ntfy's raw action syntax (repeatable)
  -e, --email ADDR      Also forward the message to this email address
      --call PHONE      Also call this phone number (voice-call the message)
  -d, --delay WHEN      Schedule delivery (e.g. 30min, tomorrow, 10am)
  -M, --markdown        Render the message body as Markdown
      --no-cache        Do not store the message on the server
      --no-firebase     Do not forward via Firebase (FCM)
  -s, --server URL      ntfy server (default: ${NTFY_DEFAULT_SERVER}, or \$NTFY_SERVER)
      --token-file PATH File to read the bearer token from
  -q, --quiet           Suppress the server's response
  -v, --verbose         Show HTTP status and timing
  -h, --help            Show this help

Auth token is read, in order: --token-file, \$NTFY_TOKEN,
\$NTFY_TOKEN_FILE, then the default file. An unreadable or empty token file
stops the request. With no token or file configured, no authentication is sent.

Examples:
  ntfy "build finished"
  ntfy -t alerts -T "Disk space" -p high -g warning "root is 95% full"
  echo "log tail here" | ntfy -t logs -M
EOF
}

require_arg() {
  if [ "$#" -lt 2 ]; then
    printf 'ntfy: %s requires an argument\n' "$1" >&2
    exit 1
  fi
}

server="${NTFY_SERVER:-$NTFY_DEFAULT_SERVER}"
topic="${NTFY_TOPIC:-$NTFY_DEFAULT_TOPIC}"
token="${NTFY_TOKEN:-}"
unset NTFY_TOKEN
token_file="${NTFY_TOKEN_FILE:-$NTFY_DEFAULT_TOKEN_FILE}"
title=""
priority=""
tags=""
click=""
attach=""
filename=""
icon=""
email=""
call=""
delay=""
markdown=0
cache=""
firebase=""
quiet=0
verbose=0
actions=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    -t | --topic)
      require_arg "$@"
      topic="$2"
      shift 2
      ;;
    -T | --title)
      require_arg "$@"
      title="$2"
      shift 2
      ;;
    -p | --priority)
      require_arg "$@"
      priority="$2"
      shift 2
      ;;
    -g | --tags)
      require_arg "$@"
      tags="$2"
      shift 2
      ;;
    -c | --click)
      require_arg "$@"
      click="$2"
      shift 2
      ;;
    -a | --attach)
      require_arg "$@"
      attach="$2"
      shift 2
      ;;
    -n | --filename)
      require_arg "$@"
      filename="$2"
      shift 2
      ;;
    -i | --icon)
      require_arg "$@"
      icon="$2"
      shift 2
      ;;
    -A | --action)
      require_arg "$@"
      actions+=("$2")
      shift 2
      ;;
    -e | --email)
      require_arg "$@"
      email="$2"
      shift 2
      ;;
    --call)
      require_arg "$@"
      call="$2"
      shift 2
      ;;
    -d | --delay)
      require_arg "$@"
      delay="$2"
      shift 2
      ;;
    -M | --markdown)
      markdown=1
      shift
      ;;
    --no-cache)
      cache="no"
      shift
      ;;
    --no-firebase)
      firebase="no"
      shift
      ;;
    -s | --server)
      require_arg "$@"
      server="$2"
      shift 2
      ;;
    --token)
      printf 'ntfy: --token is unsafe; use --token-file or NTFY_TOKEN\n' >&2
      exit 1
      ;;
    --token-file)
      require_arg "$@"
      token_file="$2"
      token=""
      shift 2
      ;;
    -q | --quiet)
      quiet=1
      shift
      ;;
    -v | --verbose)
      verbose=1
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    --)
      shift
      break
      ;;
    -*)
      printf 'ntfy: unknown option %s (see --help)\n' "$1" >&2
      exit 1
      ;;
    *)
      break
      ;;
  esac
done

message="$*"
if [ -z "$message" ] && [ ! -t 0 ]; then
  message="$(cat)"
fi
if [ -z "$message" ]; then
  printf 'ntfy: no message given (pass as an argument or pipe via stdin)\n' >&2
  exit 1
fi

if [ -z "$token" ] && [ -n "$token_file" ]; then
  if ! token="$(cat "$token_file")" || [ -z "$token" ]; then
    printf 'ntfy: token file is unreadable or empty\n' >&2
    exit 1
  fi
fi

headers=()
[ -n "$title" ] && headers+=(-H "Title: $title")
[ -n "$priority" ] && headers+=(-H "Priority: $priority")
[ -n "$tags" ] && headers+=(-H "Tags: $tags")
[ -n "$click" ] && headers+=(-H "Click: $click")
[ -n "$attach" ] && headers+=(-H "Attach: $attach")
[ -n "$filename" ] && headers+=(-H "Filename: $filename")
[ -n "$icon" ] && headers+=(-H "Icon: $icon")
[ -n "$email" ] && headers+=(-H "Email: $email")
[ -n "$call" ] && headers+=(-H "Call: $call")
[ -n "$delay" ] && headers+=(-H "Delay: $delay")
[ "$markdown" -eq 1 ] && headers+=(-H "Markdown: yes")
[ -n "$cache" ] && headers+=(-H "Cache: $cache")
[ -n "$firebase" ] && headers+=(-H "Firebase: $firebase")
if [[ "$token" == *$'\r'* || "$token" == *$'\n'* ]]; then
  printf 'ntfy: token must not contain newlines\n' >&2
  exit 1
fi
if [ -n "$token" ]; then
  headers+=(-H @/proc/self/fd/3)
fi
if [ "${#actions[@]}" -gt 0 ]; then
  joined=""
  for act in "${actions[@]}"; do
    if [ -z "$joined" ]; then joined="$act"; else joined="$joined; $act"; fi
  done
  headers+=(-H "Actions: $joined")
fi

curl_opts=(-sS --connect-timeout 10 --max-time 30)
[ "$verbose" -eq 1 ] && curl_opts+=(--write-out $'\nHTTP %{http_code}, %{time_total}s\n')
[ "$quiet" -eq 1 ] && curl_opts+=(-o /dev/null)

exec curl "${curl_opts[@]}" "${headers[@]}" --data-binary @/proc/self/fd/4 "${server%/}/$topic" \
  3< <(printf 'Authorization: Bearer %s\n' "$token") \
  4< <(printf '%s' "$message")
