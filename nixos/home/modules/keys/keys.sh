db="${XDG_CONFIG_HOME:-$HOME/.config}/keys/keybindings.json"

select_rows() {
  jq -r --arg app "${1:-}" '
    .[]
    | select($app == "" or .app == $app)
    | [ .app, (.group // ""), .keys, .desc ]
    | @tsv
  ' "$db"
}

plain() {
  select_rows "${1:-}" | gawk -F'\t' '
    {
      rows[NR] = $0
      key = $1 SUBSEP $2
      if (!(key in seen)) { seen[key] = ++groups; name[groups] = key }
      group_of[NR] = seen[key]
      if (length($3) > width) width = length($3)
    }
    END {
      for (g = 1; g <= groups; g++) {
        split(name[g], head, SUBSEP)
        printf "\n%s%s\n", head[1], (head[2] == "" ? "" : "  ·  " head[2])
        for (i = 1; i <= NR; i++) {
          if (group_of[i] != g) continue
          split(rows[i], f, "\t")
          printf "  %-*s  %s\n", width, f[3], f[4]
        }
      }
    }
  '
}

tui() {
  select_rows "${1:-}" \
    | gawk -F'\t' '{ printf "%-10s  %-22s  %-28s  %s\n", $1, $2, $3, $4 }' \
    | fzf --height=100% --reverse --prompt='  keys  ' \
        --header='type to fuzzy filter · enter/esc to close'
}

case "${1:-}" in
  "")
    tui || true
    ;;
  -p | --plain)
    plain "${2:-}"
    ;;
  -r | --rofi)
    palette="${XDG_CONFIG_HOME:-$HOME/.config}/theme/current.json"
    pick() { jq -r "$1 // empty" "$palette" 2>/dev/null || true; }
    select_rows "${2:-}" \
      | gawk -F'\t' \
          -v mono="$(pick .fonts.mono)" \
          -v tag="$(pick .accents.primary)" \
          -v key="$(pick .colors.base07)" \
          -v note="$(pick .colors.base03)" '
          function esc(s) {
            gsub(/&/, "\\&amp;", s); gsub(/</, "\\&lt;", s); gsub(/>/, "\\&gt;", s)
            return s
          }
          function paint(c) { return c == "" ? "" : " foreground=\"" c "\"" }
          BEGIN { face = mono == "" ? "monospace" : mono }
          {
            printf "<span font_family=\"%s\"><span%s>%s</span><span%s weight=\"medium\">%s</span></span>  %s<span%s size=\"small\">   %s</span>\n",
              face, paint(tag), esc(sprintf("%-10s", $1)), paint(key), esc(sprintf("%-26s", $3)),
              esc($4), paint(note), esc(tolower($2))
          }' \
      | rofi -dmenu -i -no-custom -markup-rows -p "  keybindings" \
          -theme-str 'window { width: calc( 92% min 1180px ); }
            listview { lines: 14; spacing: 0px; }
            element { children: [ element-text ]; padding: 7px 16px; }' \
          -mesg "Generated from the Nix keybinding registry — type to filter, Esc to close" \
      >/dev/null || true
    ;;
  -j | --json)
    cat "$db"
    ;;
  -h | --help)
    cat <<'EOF'
keys — every keyboard shortcut this machine is configured with

  keys                 fuzzy-searchable TUI (fzf)
  keys --plain [app]   plain text, grep-friendly
  keys --rofi [app]    rofi picker (bound to Super+/ in hyprland)
  keys --json          the raw rows

Apps: hyprland, tmux, zellij, ghostty, nvim, wlogout, zsh
Declared in home/modules/keys/registry/ — edit there, then rebuild.
EOF
    ;;
  *)
    plain "$1"
    ;;
esac
