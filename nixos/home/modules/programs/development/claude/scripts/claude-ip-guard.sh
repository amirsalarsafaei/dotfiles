country=""

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

parse_country() {
  case $1 in
    ci)
      jq -er '.country | strings | ascii_upcase | select(test("^[A-Z]{2}$"))' "$tmp/ci" 2>/dev/null
      ;;
    cf)
      [[ -r $tmp/cf ]] || return 1
      while IFS='=' read -r key value; do
        if [ "$key" = loc ] && [[ $value == [A-Z][A-Z] ]]; then
          printf '%s\n' "$value"
          return 0
        fi
      done <"$tmp/cf"
      return 1
      ;;
    iw)
      jq -er 'select(.success == true) | .country_code | strings | ascii_upcase | select(test("^[A-Z]{2}$"))' "$tmp/iw" 2>/dev/null
      ;;
  esac
}

curl -sfL --connect-timeout 3 --max-time 10 https://api.country.is/ -o "$tmp/ci" 2>/dev/null &
p1=$!
curl -sfL --connect-timeout 3 --max-time 10 https://www.cloudflare.com/cdn-cgi/trace -o "$tmp/cf" 2>/dev/null &
p2=$!
curl -sfL --connect-timeout 3 --max-time 10 https://ipwho.is/ -o "$tmp/iw" 2>/dev/null &
p3=$!

for _ in 1 2 3; do
  pid=""
  wait -n -p pid || true
  [ -n "$pid" ] || break
  case $pid in
    "$p1") provider=ci ;;
    "$p2") provider=cf ;;
    "$p3") provider=iw ;;
    *) continue ;;
  esac
  country=$(parse_country "$provider") || country=""
  [ -n "$country" ] && break
done

kill "$p1" "$p2" "$p3" 2>/dev/null || true
wait 2>/dev/null || true

if [ -z "$country" ]; then
  printf 'claude: country lookup failed across all providers; refusing to launch (fail-closed Iran guard)\n' >&2
  exit 2
fi

if [ "$country" = "IR" ]; then
  printf 'claude: refusing to launch — IP looks Iranian (country=%s)\n' "$country" >&2
  exit 2
fi
