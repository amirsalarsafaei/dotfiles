{
  lib,
  keysLib,
  cmd,
}:
let
  inherit (keysLib)
    K
    on
    inGroup
    eachDirection
    ;
  inherit (keysLib.tmux) bind unbind;

  sshSplit =
    {
      direction,
      size ? null,
      shareConnection ? true,
    }:
    let
      mode = if shareConnection then "share" else "new";
      sizeArg = lib.optionalString (size != null) " ${size}";
    in
    "run-shell '${cmd.tmuxSshSplit} ${direction} ${mode} #{pane_tty} #{q:pane_current_path}${sizeArg}'";
in
{
  prefix = "Ctrl+Space";

  binds =
    inGroup "Sessions" [
      (bind {
        on = on.ctrl K.a;
        run = "send-prefix -2";
        desc = "Send the prefix through to the app";
      })
      (bind {
        on = on.ctrl K.c;
        run = "new-session";
        desc = "New session";
      })
      (bind {
        on = on.ctrl K.f;
        run = "command-prompt -p find-session 'switch-client -t %%'";
        desc = "Find a session";
      })
      (bind {
        on = on.none K.backTab;
        run = "switch-client -l";
        desc = "Last session";
      })
    ]
    ++ inGroup "Panes" (
      [
        (bind {
          on = on.none K.minus;
          run = sshSplit { direction = "down"; };
          desc = "Split down";
        })
        (bind {
          on = on.shift K.minus;
          run = sshSplit {
            direction = "down";
            shareConnection = false;
          };
          desc = "Split down, new ssh connection";
        })
        (bind {
          on = on.none K.underscore;
          run = sshSplit { direction = "right"; };
          desc = "Split right";
        })
        (bind {
          on = on.none K.pipe;
          run = sshSplit {
            direction = "right";
            shareConnection = false;
          };
          desc = "Split right, new ssh connection";
        })
        (bind {
          on = on.none K.equal;
          run = sshSplit {
            direction = "down";
            size = "20%";
          };
          desc = "Split down, 20% tall";
        })
        (bind {
          on = on.shift K.equal;
          run = sshSplit {
            direction = "down";
            size = "20%";
            shareConnection = false;
          };
          desc = "Split down 20%, new ssh connection";
        })
        (bind {
          on = on.none K.plus;
          run = sshSplit {
            direction = "right";
            size = "20%";
          };
          desc = "Split right, 20% wide";
        })
      ]
      ++ eachDirection (
        d:
        bind {
          on = on.none d.key;
          run = "select-pane -${d.tmux}";
          desc = "Focus ${d.word}";
          repeat = true;
        }
      )
      ++ eachDirection (
        d:
        bind {
          on = on.none d.upper;
          run = "resize-pane -${d.tmux} 5";
          desc = "Resize ${d.word}";
          repeat = true;
        }
      )
      ++ [
        (bind {
          on = on.none K.greater;
          run = "swap-pane -D";
          desc = "Swap pane forward";
        })
        (bind {
          on = on.none K.less;
          run = "swap-pane -U";
          desc = "Swap pane back";
        })
      ]
    )
    ++ inGroup "Windows" [
      (unbind { key = K.n; })
      (unbind { key = K.p; })
      (bind {
        on = on.ctrl K.h;
        run = "previous-window";
        desc = "Previous window";
        repeat = true;
      })
      (bind {
        on = on.ctrl K.l;
        run = "next-window";
        desc = "Next window";
        repeat = true;
      })
      (bind {
        on = on.none K.tab;
        run = "last-window";
        desc = "Last window";
      })
    ]
    ++ inGroup "Copy mode" [
      (bind {
        on = on.none K.v;
        run = "send-keys -X begin-selection";
        desc = "Start selecting";
        table = "copy-mode-vi";
      })
      (bind {
        on = on.ctrl K.v;
        run = "send-keys -X rectangle-toggle";
        desc = "Toggle block selection";
        table = "copy-mode-vi";
      })
      (bind {
        on = on.none K.y;
        run = "send-keys -X copy-selection-and-cancel";
        desc = "Yank the selection";
        table = "copy-mode-vi";
      })
    ];
}
