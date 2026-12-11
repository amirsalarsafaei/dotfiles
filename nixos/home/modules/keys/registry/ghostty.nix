{ keysLib }:
let
  inherit (keysLib) K on inGroup;
  inherit (keysLib.ghostty) bind;
in
{
  binds =
    inGroup "Font" [
      (bind {
        on = on.ctrlShift K.equal;
        action = "increase_font_size:1";
        desc = "Bigger font";
      })
      (bind {
        on = on.ctrlShift K.minus;
        action = "decrease_font_size:1";
        desc = "Smaller font";
      })
      (bind {
        on = on.ctrl K.equal;
        action = "reset_font_size";
        desc = "Reset the font size";
      })
    ]
    ++ inGroup "Clipboard" [
      (bind {
        on = on.ctrlShift K.c;
        action = "copy_to_clipboard";
        desc = "Copy";
      })
      (bind {
        on = on.ctrlShift K.v;
        action = "paste_from_clipboard";
        desc = "Paste";
      })
    ]
    ++ inGroup "Terminal" [
      (bind {
        on = on.ctrlShift K.r;
        action = "reload_config";
        desc = "Reload the terminal config";
      })
    ];
}
