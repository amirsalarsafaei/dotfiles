{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) mkKeymap normalKeymap;

  splitKey =
    key: fn: desc:
    normalKeymap key { __raw = ''function() require("smart-splits").${fn}() end''; } { inherit desc; };
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim = {
      keymaps = [
        (normalKeymap "<leader>ee" "<cmd>NvimTreeToggle<CR>" { desc = "Toggle file explorer"; })
        (normalKeymap "<leader>ef" "<cmd>NvimTreeFindFileToggle<CR>" { desc = "Find file in explorer"; })
        (normalKeymap "<leader>ec" "<cmd>NvimTreeCollapse<CR>" { desc = "Collapse explorer"; })
        (normalKeymap "<leader>er" "<cmd>NvimTreeRefresh<CR>" { desc = "Refresh explorer"; })

        (normalKeymap "<leader>xx" "<cmd>Trouble diagnostics toggle<CR>" { desc = "Diagnostics"; })
        (normalKeymap "<leader>xX" "<cmd>Trouble diagnostics toggle filter.buf=0<CR>" {
          desc = "Buffer diagnostics";
        })
        (normalKeymap "<leader>xs" "<cmd>Trouble symbols toggle focus=false<CR>" { desc = "Symbols"; })
        (normalKeymap "<leader>xl" "<cmd>Trouble lsp toggle focus=false win.position=right<CR>" {
          desc = "LSP definitions";
        })
        (normalKeymap "<leader>xL" "<cmd>Trouble loclist toggle<CR>" { desc = "Location list"; })
        (normalKeymap "<leader>xq" "<cmd>Trouble qflist toggle<CR>" { desc = "Quickfix list"; })
        (normalKeymap "<leader>xt" "<cmd>Trouble todo toggle<CR>" { desc = "TODOs (Trouble)"; })

        (normalKeymap "<leader>qs" { __raw = ''function() require("persistence").load() end''; } {
          desc = "Restore Session";
        })
        (normalKeymap "<leader>qS" { __raw = ''function() require("persistence").select() end''; } {
          desc = "Select Session";
        })
        (normalKeymap "<leader>ql" {
          __raw = ''function() require("persistence").load({ last = true }) end'';
        } { desc = "Restore Last Session"; })
        (normalKeymap "<leader>qd" { __raw = ''function() require("persistence").stop() end''; } {
          desc = "Don't Save Session";
        })

        (normalKeymap "]t" {
          __raw = ''function() require("todo-comments").jump_next() end'';
        } { desc = "Next TODO"; })
        (normalKeymap "[t" {
          __raw = ''function() require("todo-comments").jump_prev() end'';
        } { desc = "Prev TODO"; })

        (splitKey "<A-h>" "resize_left" "Resize left")
        (splitKey "<A-j>" "resize_down" "Resize down")
        (splitKey "<A-k>" "resize_up" "Resize up")
        (splitKey "<A-l>" "resize_right" "Resize right")
        (splitKey "<C-h>" "move_cursor_left" "Move to the left window or pane")
        (splitKey "<C-j>" "move_cursor_down" "Move to the window or pane below")
        (splitKey "<C-k>" "move_cursor_up" "Move to the window or pane above")
        (splitKey "<C-l>" "move_cursor_right" "Move to the right window or pane")
        (splitKey "<leader><leader>h" "swap_buf_left" "Swap left")
        (splitKey "<leader><leader>j" "swap_buf_down" "Swap down")
        (splitKey "<leader><leader>k" "swap_buf_up" "Swap up")
        (splitKey "<leader><leader>l" "swap_buf_right" "Swap right")

        (mkKeymap [ "n" "x" "o" ] "s" { __raw = ''function() require("flash").jump() end''; } {
          desc = "Flash";
        })
        (mkKeymap [ "n" "x" "o" ] "S" {
          __raw = ''function() require("flash").treesitter() end'';
        } { desc = "Flash Treesitter"; })
        (mkKeymap "o" "r" { __raw = ''function() require("flash").remote() end''; } {
          desc = "Remote Flash";
        })
        (mkKeymap [ "o" "x" ] "R" {
          __raw = ''function() require("flash").treesitter_search() end'';
        } { desc = "Treesitter Search"; })
        (mkKeymap "c" "<c-s>" { __raw = ''function() require("flash").toggle() end''; } {
          desc = "Toggle Flash Search";
        })
      ];

      plugins = {
        nvim-tree = {
          enable = true;
          openOnSetup = false;
          settings = {
            view = {
              width = 35;
              relativenumber = true;
            };
            filters = {
              dotfiles = false;
              git_ignored = false;
              custom = [
                "^.git$"
                "^node_modules$"
                "^__pycache__$"
                "^\\.DS_Store$"
              ];
            };
            git = {
              enable = true;
              show_on_dirs = true;
            };
            diagnostics = {
              enable = true;
              show_on_dirs = true;
              show_on_open_dirs = true;
            };
            modified = {
              enable = true;
              show_on_dirs = true;
            };
            renderer = {
              group_empty = true;
              highlight_git = true;
              highlight_opened_files = "name";
              highlight_modified = "name";
              indent_markers.enable = true;
              icons = {
                show = {
                  git = true;
                  folder = true;
                  file = true;
                  folder_arrow = true;
                };
                glyphs = {
                  default = "󰈚";
                  symlink = "";
                  folder = {
                    default = "";
                    empty = "";
                    empty_open = "";
                    open = "";
                    symlink = "";
                    symlink_open = "";
                    arrow_open = "";
                    arrow_closed = "";
                  };
                  git = {
                    unstaged = "✗";
                    staged = "✓";
                    unmerged = "";
                    renamed = "➜";
                    untracked = "★";
                    deleted = "";
                    ignored = "◌";
                  };
                };
              };
            };
            actions.open_file = {
              quit_on_open = false;
              window_picker.enable = true;
            };
            update_focused_file = {
              enable = true;
              update_root = false;
            };
          };
        };

        flash.enable = true;
        trouble = {
          enable = true;
          settings.focus = true;
        };
        todo-comments.enable = true;

        smart-splits = {
          enable = true;
          package = pkgs.vimUtils.buildVimPlugin {
            inherit (pkgs.stable.vimPlugins.smart-splits-nvim)
              pname
              version
              src
              nvimSkipModules
              ;
          };
          settings = {
            ignored_filetypes = [
              "nofile"
              "quickfix"
              "qf"
              "prompt"
            ];
            ignored_buftypes = [ "nofile" ];
            zellij_move_focus_or_tab = true;
          };
        };

        persistence = {
          enable = true;
          settings = { };
        };
      };
    };
  };
}
