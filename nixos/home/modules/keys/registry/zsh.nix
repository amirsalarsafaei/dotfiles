{ keysLib }:
let
  inherit (keysLib) doc inGroup;
in
{
  docs = inGroup "Line editor" [
    (doc {
      keys = "Ctrl+n";
      desc = "navi widget — insert a command from the cheatsheets";
    })
    (doc {
      keys = "Ctrl+g";
      desc = "Edit the current command line in nvim";
    })
    (doc {
      keys = "→ / End";
      desc = "Accept the autosuggestion";
    })
    (doc {
      keys = "↑ / ↓";
      desc = "History search on the prefix already typed";
    })
  ];
}
