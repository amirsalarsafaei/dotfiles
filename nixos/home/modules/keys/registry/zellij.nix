{
  lib,
  keysLib,
}:
let
  inherit (keysLib)
    K
    on
    doc
    inGroup
    eachDirection
    ;
  zbind = keysLib.zellij.bind;

  tabDigits = [
    "1"
    "2"
    "3"
    "4"
    "5"
    "6"
    "7"
    "8"
    "9"
  ];

  goToTab =
    group:
    inGroup group (
      map (
        n:
        zbind {
          on = on.none K.${n};
          run = [
            "GoToTab ${n};"
            ''SwitchToMode "Normal";''
          ];
          desc = "Go to tab ${n}";
        }
      ) tabDigits
    );

  editScrollback =
    group:
    zbind {
      on = [ (on.none K.e) ];
      run = [
        "EditScrollback;"
        ''SwitchToMode "Normal";''
      ];
      desc = "Hand the scrollback to nvim";
      inherit group;
    };

  closePane =
    group:
    zbind {
      on = on.none K.x;
      run = [
        "CloseFocus;"
        ''SwitchToMode "Normal";''
      ];
      desc = "Close pane";
      inherit group;
    };

  plugin = key: name: desc: {
    inherit key name desc;
  };
in
rec {
  prefix = "Ctrl+Space";

  navigation = inGroup "Panes, no prefix" (
    eachDirection (
      d:
      zbind {
        on = on.ctrl d.key;
        run = ''
          MessagePlugin "vim-zellij-navigator" {
              name "move_focus";
              payload "${lib.toLower d.word}";
          };'';
        desc = "Focus ${d.word} (passes through to nvim windows first)";
      }
    )
  );

  prefixEnter = inGroup "Modes" [
    (zbind {
      on = on.ctrl K.space;
      run = ''SwitchToMode "Tmux";'';
      desc = "Prefix — everything else is behind this key";
    })
  ];

  leaveMode = inGroup "Modes" [
    (zbind {
      on = [
        (on.none K.enter)
        (on.none K.esc)
      ];
      run = ''SwitchToMode "Normal";'';
      desc = "Back to normal mode";
    })
  ];

  prefixed =
    inGroup "Modes" [
      (zbind {
        on = on.ctrl K.space;
        run = [
          "Write 0;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Send a literal Ctrl+Space to the app";
      })
      (zbind {
        on = on.ctrl K.p;
        run = ''SwitchToMode "Pane";'';
        desc = "Pane mode (Esc to leave)";
      })
      (zbind {
        on = on.ctrl K.n;
        run = ''SwitchToMode "Resize";'';
        desc = "Resize mode, hjkl grows and HJKL shrinks (Esc to leave)";
      })
      (zbind {
        on = on.ctrl K.t;
        run = ''SwitchToMode "Tab";'';
        desc = "Tab mode, x closes the tab (Esc to leave)";
      })
      (zbind {
        on = on.ctrl K.o;
        run = ''SwitchToMode "Session";'';
        desc = "Session mode (Esc to leave)";
      })
      (zbind {
        on = on.none K.bracketOpen;
        run = ''SwitchToMode "Scroll";'';
        desc = "Scroll mode";
      })
      (zbind {
        on = on.none K.m;
        run = ''SwitchToMode "Move";'';
        desc = "Move mode";
      })
    ]
    ++ inGroup "Panes" (
      [
        (zbind {
          on = [
            (on.none K.dquote)
            (on.none K.minus)
            (on.none K.equal)
          ];
          run = [
            ''NewPane "Down";''
            ''SwitchToMode "Normal";''
          ];
          desc = "Split down";
        })
        (zbind {
          on = [
            (on.none K.percent)
            (on.none K.pipe)
            (on.none K.underscore)
            (on.none K.plus)
          ];
          run = [
            ''NewPane "Right";''
            ''SwitchToMode "Normal";''
          ];
          desc = "Split right";
        })
      ]
      ++ eachDirection (
        d:
        zbind {
          on = on.none d.key;
          run = ''MoveFocus "${d.zellij}";'';
          desc = "Focus ${d.word}";
        }
      )
      ++ eachDirection (
        d:
        zbind {
          on = on.none d.arrow;
          run = [
            ''MoveFocus "${d.zellij}";''
            ''SwitchToMode "Normal";''
          ];
          desc = "Focus ${d.word} and leave the prefix";
        }
      )
      ++ eachDirection (
        d:
        zbind {
          on = on.none d.upper;
          run = ''Resize "Increase ${d.zellij}";'';
          desc = "Resize ${d.word}";
        }
      )
      ++ [
        (zbind {
          on = on.none K.o;
          run = "FocusNextPane;";
          desc = "Next pane";
        })
        (closePane "Panes")
        (zbind {
          on = on.none K.z;
          run = [
            "ToggleFocusFullscreen;"
            ''SwitchToMode "Normal";''
          ];
          desc = "Zoom the pane (fullscreen)";
        })
        (zbind {
          on = on.none K.less;
          run = "MovePaneBackwards;";
          desc = "Move pane back";
        })
        (zbind {
          on = on.none K.greater;
          run = "MovePane;";
          desc = "Move pane forward";
        })
        (zbind {
          on = on.none K.r;
          run = [
            ''SwitchToMode "RenamePane";''
            "PaneNameInput 0;"
          ];
          desc = "Rename pane";
        })
      ]
    )
    ++ inGroup "Tabs" [
      (zbind {
        on = on.none K.c;
        run = [
          "NewTab;"
          ''SwitchToMode "Normal";''
        ];
        desc = "New tab";
      })
      (zbind {
        on = on.none K.comma;
        run = [
          ''SwitchToMode "RenameTab";''
          "TabNameInput 0;"
        ];
        desc = "Rename tab";
      })
      (zbind {
        on = [
          (on.ctrl K.h)
          (on.none K.p)
        ];
        run = "GoToPreviousTab;";
        desc = "Previous tab";
      })
      (zbind {
        on = [
          (on.ctrl K.l)
          (on.none K.n)
        ];
        run = "GoToNextTab;";
        desc = "Next tab";
      })
      (zbind {
        on = on.none K.tab;
        run = [
          "ToggleTab;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Last tab";
      })
      (zbind {
        on = on.none K.semicolon;
        run = ''MoveTab "Left";'';
        desc = "Move tab left";
      })
      (zbind {
        on = on.none K.period;
        run = ''MoveTab "Right";'';
        desc = "Move tab right";
      })
    ]
    ++ goToTab "Tabs"
    ++ inGroup "Session & tools" [
      (zbind {
        on = on.none K.d;
        run = "Detach;";
        desc = "Detach from the session";
      })
      (zbind {
        on = on.none K.Q;
        run = "Quit;";
        desc = "Quit zellij";
      })
      (zbind {
        on = on.none K.E;
        run = [
          "EditScrollback;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Open the whole scrollback in nvim";
      })
      (zbind {
        on = [
          (on.none K.f)
          (on.ctrl K.f)
        ];
        run = [
          ''
            LaunchOrFocusPlugin "session-manager" {
                floating true
                move_to_focused_tab true
            };''
          ''SwitchToMode "Normal";''
        ];
        desc = "Session manager — fuzzy-find a session, tab or pane and switch to it";
      })
      (zbind {
        on = on.ctrl K.c;
        run = [
          ''
            LaunchOrFocusPlugin "session-manager" {
                floating true
                move_to_focused_tab true
            };''
          ''SwitchToMode "Normal";''
        ];
        desc = "New session — opens the manager, Ctrl+w inside jumps to the new-session screen";
      })
      (zbind {
        on = on.none K.a;
        run = [
          "ToggleSessionCard;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Toggle the Zellij inbox for Claude, Codex and other pane activity";
      })
    ];

  paneMode = inGroup "Pane mode" (
    eachDirection (
      d:
      zbind {
        on = [
          (on.none d.key)
          (on.none d.arrow)
        ];
        run = ''MoveFocus "${d.zellij}";'';
        desc = "Focus ${d.word}";
      }
    )
    ++ [
      (zbind {
        on = on.none K.p;
        run = "SwitchFocus;";
        desc = "Focus the previously focused pane";
      })
      (zbind {
        on = on.none K.n;
        run = [
          "NewPane;"
          ''SwitchToMode "Normal";''
        ];
        desc = "New pane";
      })
      (zbind {
        on = on.none K.d;
        run = [
          ''NewPane "Down";''
          ''SwitchToMode "Normal";''
        ];
        desc = "Split down";
      })
      (zbind {
        on = on.none K.r;
        run = [
          ''NewPane "Right";''
          ''SwitchToMode "Normal";''
        ];
        desc = "Split right";
      })
      (closePane "Pane mode")
      (zbind {
        on = on.none K.f;
        run = [
          "ToggleFocusFullscreen;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Zoom the pane (fullscreen)";
      })
      (zbind {
        on = on.none K.z;
        run = [
          "TogglePaneFrames;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Toggle pane frames";
      })
      (zbind {
        on = on.none K.c;
        run = [
          ''SwitchToMode "RenamePane";''
          "PaneNameInput 0;"
        ];
        desc = "Rename pane";
      })
    ]
  );

  tabMode =
    inGroup "Tab mode" [
      (zbind {
        on = on.none K.r;
        run = [
          ''SwitchToMode "RenameTab";''
          "TabNameInput 0;"
        ];
        desc = "Rename tab";
      })
      (zbind {
        on = [
          (on.none K.h)
          (on.none K.left)
          (on.none K.k)
          (on.none K.up)
        ];
        run = "GoToPreviousTab;";
        desc = "Previous tab";
      })
      (zbind {
        on = [
          (on.none K.l)
          (on.none K.right)
          (on.none K.j)
          (on.none K.down)
        ];
        run = "GoToNextTab;";
        desc = "Next tab";
      })
      (zbind {
        on = on.none K.n;
        run = [
          "NewTab;"
          ''SwitchToMode "Normal";''
        ];
        desc = "New tab";
      })
      (zbind {
        on = on.none K.x;
        run = [
          "CloseTab;"
          ''SwitchToMode "Normal";''
        ];
        desc = "Close tab";
      })
      (zbind {
        on = on.none K.tab;
        run = "ToggleTab;";
        desc = "Last tab";
      })
    ]
    ++ goToTab "Tab mode";

  resizeMode = inGroup "Resize mode" (
    eachDirection (
      d:
      zbind {
        on = [
          (on.none d.key)
          (on.none d.arrow)
        ];
        run = ''Resize "Increase ${d.zellij}";'';
        desc = "Grow ${d.word}";
      }
    )
    ++ eachDirection (
      d:
      zbind {
        on = on.none d.upper;
        run = ''Resize "Decrease ${d.zellij}";'';
        desc = "Shrink ${d.word}";
      }
    )
    ++ [
      (zbind {
        on = [
          (on.none K.equal)
          (on.none K.plus)
        ];
        run = ''Resize "Increase";'';
        desc = "Grow the pane";
      })
      (zbind {
        on = on.none K.minus;
        run = ''Resize "Decrease";'';
        desc = "Shrink the pane";
      })
    ]
  );

  moveMode = inGroup "Move mode" (
    eachDirection (
      d:
      zbind {
        on = [
          (on.none d.key)
          (on.none d.arrow)
        ];
        run = ''MovePane "${d.zellij}";'';
        desc = "Move the pane ${d.word}";
      }
    )
    ++ [
      (zbind {
        on = [
          (on.none K.n)
          (on.none K.tab)
        ];
        run = "MovePane;";
        desc = "Move the pane forward";
      })
      (zbind {
        on = on.none K.p;
        run = "MovePaneBackwards;";
        desc = "Move the pane back";
      })
    ]
  );

  scrollMotions = inGroup "Scrollback" [
    (zbind {
      on = on.ctrl K.c;
      run = [
        "ScrollToBottom;"
        ''SwitchToMode "Normal";''
      ];
      desc = "Jump to the bottom and leave";
    })
    (zbind {
      on = [
        (on.none K.j)
        (on.none K.down)
      ];
      run = "ScrollDown;";
      desc = "Down a line";
    })
    (zbind {
      on = [
        (on.none K.k)
        (on.none K.up)
      ];
      run = "ScrollUp;";
      desc = "Up a line";
    })
    (zbind {
      on = [
        (on.ctrl K.f)
        (on.none K.pageDown)
        (on.none K.right)
        (on.none K.l)
      ];
      run = "PageScrollDown;";
      desc = "Down a page";
    })
    (zbind {
      on = [
        (on.ctrl K.b)
        (on.none K.pageUp)
        (on.none K.left)
        (on.none K.h)
      ];
      run = "PageScrollUp;";
      desc = "Up a page";
    })
    (zbind {
      on = on.none K.d;
      run = "HalfPageScrollDown;";
      desc = "Down half a page";
    })
    (zbind {
      on = on.none K.u;
      run = "HalfPageScrollUp;";
      desc = "Up half a page";
    })
  ];

  scrollMode = scrollMotions ++ [
    (editScrollback "Scrollback")
    (zbind {
      on = on.none K.s;
      run = [
        ''SwitchToMode "EnterSearch";''
        "SearchInput 0;"
      ];
      desc = "Search the buffer";
      group = "Scrollback";
    })
  ];

  searchMode =
    scrollMotions
    ++ inGroup "Search" [
      (editScrollback "Search")
      (zbind {
        on = on.none K.n;
        run = ''Search "down";'';
        desc = "Next hit";
      })
      (zbind {
        on = on.none K.p;
        run = ''Search "up";'';
        desc = "Previous hit";
      })
      (zbind {
        on = on.none K.c;
        run = ''SearchToggleOption "CaseSensitivity";'';
        desc = "Toggle case sensitivity";
      })
      (zbind {
        on = on.none K.w;
        run = ''SearchToggleOption "Wrap";'';
        desc = "Toggle wrap-around";
      })
      (zbind {
        on = on.none K.o;
        run = ''SearchToggleOption "WholeWord";'';
        desc = "Toggle whole-word matching";
      })
    ];

  enterSearchMode = inGroup "Search" [
    (zbind {
      on = [
        (on.ctrl K.c)
        (on.none K.esc)
      ];
      run = ''SwitchToMode "Scroll";'';
      desc = "Cancel the search";
    })
    (zbind {
      on = on.none K.enter;
      run = ''SwitchToMode "Search";'';
      desc = "Run the search";
    })
  ];

  renameTabMode = inGroup "Tabs" [
    (zbind {
      on = on.ctrl K.c;
      run = ''SwitchToMode "Normal";'';
      desc = "Keep the new name";
    })
    (zbind {
      on = on.none K.esc;
      run = [
        "UndoRenameTab;"
        ''SwitchToMode "Tab";''
      ];
      desc = "Cancel the rename";
    })
  ];

  renamePaneMode = inGroup "Panes" [
    (zbind {
      on = on.ctrl K.c;
      run = ''SwitchToMode "Normal";'';
      desc = "Keep the new name";
    })
    (zbind {
      on = on.none K.esc;
      run = [
        "UndoRenamePane;"
        ''SwitchToMode "Pane";''
      ];
      desc = "Cancel the rename";
    })
  ];

  sessionMode = inGroup "Session mode" (
    [
      (zbind {
        on = on.none K.d;
        run = "Detach;";
        desc = "Detach from the session";
      })
    ]
    ++
      map
        (
          p:
          zbind {
            on = on.none p.key;
            run = [
              ''
                LaunchOrFocusPlugin "${p.name}" {
                    floating true
                    move_to_focused_tab true
                };''
              ''SwitchToMode "Normal";''
            ];
            inherit (p) desc;
          }
        )
        [
          (plugin K.w "session-manager" "Session manager")
          (plugin K.c "configuration" "Zellij's own configuration screen")
          (plugin K.a "zellij:about" "About zellij")
          (plugin K.s "zellij:share" "Share the session")
          (plugin K.l "zellij:layout-manager" "Layout manager")
        ]
  );

  docs = inGroup "Copying" [
    (doc {
      keys = "drag the mouse";
      desc = "Selects and copies on release, no mode needed";
    })
    (doc {
      keys = "${prefix} [ then e";
      desc = "Scroll mode, then the whole buffer in nvim — select and y there";
    })
    (doc {
      keys = "${prefix} [ then s";
      desc = "Search the buffer (n / p between hits), then e";
    })
    (doc {
      keys = "${prefix} E";
      desc = "Straight from a normal pane into nvim";
    })
  ];
}
