{
  lib,
  keysLib,
  cmd,
}:
let
  inherit (keysLib)
    K
    on
    doc
    inGroup
    eachDirection
    ;
  inherit (keysLib.hypr) bind exec nudgeSubmap;
in
{
  binds =
    inGroup "Session" [
      (exec {
        on = on.super K.enter;
        cmd = cmd.terminal;
        desc = "Open a terminal";
      })
      (exec {
        on = on.superShift K.enter;
        cmd = cmd.terminalSessionPicker;
        desc = "Open the Zellij session picker";
      })
      (exec {
        on = on.super K.space;
        cmd = cmd.menu;
        desc = "App launcher";
      })
      (exec {
        on = on.superShift K.space;
        cmd = cmd.windows;
        desc = "Search open windows and jump to one";
      })
      (bind {
        on = on.super K.tab;
        dsp = ''function() hl.plugin.hyprtasking.toggle("cursor") end'';
        desc = "Workspace overview";
      })
      (exec {
        on = on.super K.d;
        cmd = cmd.sidebarToggle;
        desc = "Toggle the sidebar dashboard";
      })
      (exec {
        on = on.super K.g;
        cmd = cmd.widgetsToggle;
        desc = "Toggle the desktop widget board";
      })
      (exec {
        on = on.super K.c;
        cmd = cmd.agentsPick;
        desc = "Pick a Claude or Codex agent in the sidebar";
      })
      (exec {
        on = on.super K.slash;
        cmd = cmd.keysRofi;
        desc = "Show every keybinding";
      })
      (exec {
        on = on.super K.x;
        cmd = "loginctl lock-session";
        desc = "Lock the session";
      })
      (exec {
        on = on.super K.esc;
        cmd = "wlogout -p layer-shell";
        desc = "Power menu";
      })
      (bind {
        on = on.superShift K.Q;
        dsp = "hl.dsp.exit()";
        desc = "Quit Hyprland";
      })
      (exec {
        on = on.superShift K.b;
        cmd = cmd.barToggle;
        desc = "Show or hide the bar";
      })
      (exec {
        on = on.super K.y;
        cmd = cmd.lyricsToggle;
        desc = "Wallpaper: float the synced lyrics over the sky";
      })
      (exec {
        on = on.superShift K.g;
        cmd = cmd.focusMode;
        desc = "Focus mode: no gaps, no bar";
      })
      (exec {
        on = on.super K.N;
        cmd = "swaync-client -t -sw";
        desc = "Toggle the notification centre";
      })
      (exec {
        on = on.super K.a;
        cmd = cmd.agendaShow;
        desc = "Show today's agenda";
      })
      (exec {
        on = on.superShift K.a;
        cmd = cmd.agendaDone;
        desc = "Mark the current agenda event done";
      })
      (exec {
        on = on.super K.v;
        cmd = cmd.clipboard;
        desc = "Clipboard history";
      })
      (exec {
        on = on.superShift K.V;
        cmd = "yubikey-totp";
        desc = "YubiKey TOTP code";
      })
      (exec {
        on = on.none K.printScreen;
        cmd = cmd.screenshot;
        desc = "Screenshot a region to the clipboard";
      })
      (exec {
        on = on.superShift K.P;
        cmd = cmd.screenshot;
        desc = "Screenshot a region to the clipboard";
      })
      (exec {
        on = on.superShift K.C;
        cmd = "hyprpicker -a -f hex";
        desc = "Pick a colour to the clipboard";
      })
    ]
    ++ inGroup "Windows" [
      (bind {
        on = on.super K.mouseLeft;
        dsp = "hl.dsp.window.drag()";
        desc = "Move window with the mouse";
        flavor = "mouse";
      })
      (bind {
        on = on.super K.mouseRight;
        dsp = "hl.dsp.window.resize()";
        desc = "Resize window with the mouse";
        flavor = "mouse";
      })
      (bind {
        on = on.super K.w;
        dsp = "hl.dsp.window.close()";
        desc = "Close the focused window";
      })
      (bind {
        on = on.superShift K.t;
        dsp = ''hl.dsp.window.float({ action = "toggle" })'';
        desc = "Toggle floating";
      })
      (bind {
        on = on.super K.f;
        dsp = ''hl.dsp.window.fullscreen({ mode = "maximized" })'';
        desc = "Maximize (keep the bar)";
      })
      (bind {
        on = on.superShift K.F;
        dsp = ''hl.dsp.window.fullscreen({ mode = "fullscreen" })'';
        desc = "Fullscreen";
      })
      (bind {
        on = on.super K.P;
        dsp = "hl.dsp.window.pseudo()";
        desc = "Toggle pseudo-tiling";
      })
    ]
    ++ inGroup "Focus" (
      eachDirection (
        d:
        bind {
          on = on.super d.key;
          dsp = ''hl.dsp.focus({ direction = "${d.word}" })'';
          desc = "Focus ${d.word}";
        }
      )
      ++ eachDirection (
        d:
        bind {
          on = on.superShift d.key;
          dsp = ''hl.dsp.window.swap({ direction = "${d.word}" })'';
          desc = "Swap window ${d.word}";
        }
      )
      ++ eachDirection (
        d:
        bind {
          on = on.superAlt d.key;
          dsp = "hl.dsp.window.resize({ ${
            {
              h = "x = -40, y = 0";
              l = "x = 40, y = 0";
              k = "x = 0, y = -40";
              j = "x = 0, y = 40";
            }
            .${d.key.id}
          }, relative = true })";
          desc = "Resize ${d.word}";
          flavor = "repeat";
        }
      )
    )
    ++ inGroup "Workspaces" (
      eachDirection (
        d:
        bind {
          on = on.superCtrl d.key;
          dsp = ''function() hl.plugin.hyprtasking.move("${d.word}") end'';
          desc = "Slide to the workspace ${d.word} in the overview grid";
        }
      )
      ++
        lib.concatMap
          (n: [
            (exec {
              on = on.super K.${n};
              cmd = "${cmd.workspaceSplit} focus ${n}";
              desc = "Go to workspace ${n} on this monitor";
            })
            (exec {
              on = on.superShift K.${n};
              cmd = "${cmd.workspaceSplit} move ${n}";
              desc = "Move window to workspace ${n} on this monitor";
            })
          ])
          [
            "1"
            "2"
            "3"
            "4"
            "5"
          ]
      ++ [
        (bind {
          on = on.superCtrl K.n;
          dsp = ''hl.dsp.focus({ workspace = "m+1" })'';
          desc = "Next workspace on this monitor";
        })
        (bind {
          on = on.superCtrl K.p;
          dsp = ''hl.dsp.focus({ workspace = "m-1" })'';
          desc = "Previous workspace on this monitor";
        })
        (bind {
          on = on.super K.wheelDown;
          dsp = ''hl.dsp.focus({ workspace = "m+1" })'';
          desc = "Next workspace on this monitor";
        })
        (bind {
          on = on.super K.wheelUp;
          dsp = ''hl.dsp.focus({ workspace = "m-1" })'';
          desc = "Previous workspace on this monitor";
        })
        (bind {
          on = on.super K.S;
          dsp = ''hl.dsp.workspace.toggle_special("magic")'';
          desc = "Toggle the scratchpad";
        })
        (bind {
          on = on.superShift K.S;
          dsp = ''hl.dsp.window.move({ workspace = "special:magic" })'';
          desc = "Move window to the scratchpad";
        })
        (exec {
          on = on.super K.o;
          cmd = cmd.spotifySpace;
          desc = "Toggle the Spotify space (launches Spotify if needed)";
        })
        (bind {
          on = on.super K.left;
          dsp = ''hl.dsp.focus({ monitor = "-1" })'';
          desc = "Focus the previous monitor";
        })
        (bind {
          on = on.super K.right;
          dsp = ''hl.dsp.focus({ monitor = "+1" })'';
          desc = "Focus the next monitor";
        })
      ]
    )
    ++ inGroup "Monitors" [
      (bind {
        on = on.superShift K.left;
        dsp = ''hl.dsp.window.move({ monitor = "-1" })'';
        desc = "Move window to the previous monitor";
      })
      (bind {
        on = on.superShift K.right;
        dsp = ''hl.dsp.window.move({ monitor = "+1" })'';
        desc = "Move window to the next monitor";
      })
      (bind {
        on = on.superAlt K.left;
        dsp = ''hl.dsp.workspace.move({ monitor = "-1" })'';
        desc = "Move workspace to the previous monitor";
      })
      (bind {
        on = on.superAlt K.right;
        dsp = ''hl.dsp.workspace.move({ monitor = "+1" })'';
        desc = "Move workspace to the next monitor";
      })
      (exec {
        on = on.superShift K.D;
        cmd = cmd.displayMenu;
        desc = "Display layout menu";
      })
      (exec {
        on = on.none K.lidClose;
        cmd = "${cmd.displayLid} sync";
        desc = "Turn the laptop panel off while an external monitor is connected";
        flavor = "switch";
      })
      (exec {
        on = on.none K.lidOpen;
        cmd = "${cmd.displayLid} open";
        desc = "Turn the laptop panel back on";
        flavor = "switch";
      })
    ]
    ++ inGroup "Workspaces" [
      (bind {
        on = on.superCtrl K.left;
        dsp = ''hl.dsp.workspace.swap_monitors({ monitor1 = "current", monitor2 = "-1" })'';
        desc = "Swap workspaces with the previous monitor";
      })
      (bind {
        on = on.superCtrl K.right;
        dsp = ''hl.dsp.workspace.swap_monitors({ monitor1 = "current", monitor2 = "+1" })'';
        desc = "Swap workspaces with the next monitor";
      })
    ]
    ++ inGroup "Media" [
      (exec {
        on = on.none K.volumeUp;
        cmd = "volume up";
        desc = "Volume up";
        flavor = "media";
      })
      (exec {
        on = on.none K.volumeDown;
        cmd = "volume down";
        desc = "Volume down";
        flavor = "media";
      })
      (exec {
        on = on.none K.volumeMute;
        cmd = "volume mute";
        desc = "Mute";
        flavor = "media";
      })
      (exec {
        on = on.none K.brightnessUp;
        cmd = "brightness up";
        desc = "Screen brighter";
        flavor = "media";
      })
      (exec {
        on = on.none K.brightnessDown;
        cmd = "brightness down";
        desc = "Screen dimmer";
        flavor = "media";
      })
      (exec {
        on = on.none K.launchA;
        cmd = "kbdbacklight down";
        desc = "Keyboard backlight down";
        flavor = "media";
      })
      (exec {
        on = on.super K.launchA;
        cmd = "kbdbacklight up";
        desc = "Keyboard backlight up";
        flavor = "media";
      })
      (exec {
        on = on.none K.kbdBrightnessDown;
        cmd = "kbdbacklight down";
        desc = "Keyboard backlight down";
        flavor = "media";
      })
      (exec {
        on = on.superShift K.o;
        cmd = "oled-toggle";
        desc = "Toggle internal OLED display";
      })
    ];

  submaps = [
    (nudgeSubmap {
      name = "move";
      enter = on.super K.M;
      action = "move";
      desc = "Move window";
    })
    (nudgeSubmap {
      name = "resize";
      enter = on.super K.R;
      action = "resize";
      desc = "Resize window";
    })
  ];

  docs = inGroup "Modes" [
    (doc {
      keys = "Super+M";
      desc = "Move mode: hjkl nudges, Shift finer, Ctrl coarser, Esc exits";
    })
    (doc {
      keys = "Super+R";
      desc = "Resize mode: hjkl resizes, Shift finer, Ctrl coarser, Esc exits";
    })
  ];
}
