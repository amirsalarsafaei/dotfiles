{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.neovim;
  helpers = import ./lib.nix { inherit lib config; };
  inherit (helpers) normalKeymap;
  pickerKey =
    key: picker: desc:
    normalKeymap key "<cmd>Telescope ${picker}<CR>" { inherit desc; };
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim = {
      keymaps = [
        (normalKeymap "<leader>ft" "<cmd>TodoTelescope<CR>" { desc = "Find TODOs"; })
        (normalKeymap "<leader>fp" "<cmd>Telescope zoxide list<CR>" { desc = "Switch project (zoxide)"; })
        (pickerKey "<leader>ff" "find_files" "Find a file")
        (pickerKey "<leader>fg" "live_grep" "Search project text")
        (pickerKey "<leader>fw" "grep_string" "Find word under cursor in project")
        (pickerKey "<leader>fb" "buffers" "Switch buffer")
        (pickerKey "<leader>fr" "oldfiles" "Open a recent file")
        (pickerKey "<leader>fh" "help_tags" "Search help")
        (pickerKey "<leader>fc" "commands" "Find a command")
        (pickerKey "<leader>fk" "keymaps" "Find a keybinding")
        (pickerKey "<leader>fd" "diagnostics" "Find diagnostics")
        (pickerKey "<leader>fs" "lsp_document_symbols" "Find a symbol in this file")
        (pickerKey "<leader>fS" "lsp_dynamic_workspace_symbols" "Find a symbol in the workspace")
        (pickerKey "<leader>f." "resume" "Resume last picker")
        (pickerKey "<leader>f/" "current_buffer_fuzzy_find" "Find text in this buffer")
        (pickerKey "<leader>gc" "git_commits" "Browse Git commits")
        (pickerKey "<leader>gs" "git_status" "Browse changed files")
        (pickerKey "<leader>H/" "search_history" "Recall a search")
        (pickerKey "<leader>H:" "command_history" "Recall a command")
        (pickerKey "<leader>Hj" "jumplist" "Return to a jump location")
      ];

      plugins.telescope = {
        enable = true;
        extensions = {
          fzf-native.enable = true;
          ui-select.enable = true;
          zoxide = {
            enable = true;
            settings = {
              prompt_title = "Projects";
              mappings.default = {
                action.__raw = ''
                  function(selection)
                    local persistence = require("persistence")
                    if persistence.active() then
                      persistence.save()
                    end
                    vim.cmd.cd(selection.path)
                  end
                '';
                after_action.__raw = ''
                  function()
                    local persistence = require("persistence")
                    if vim.fn.filereadable(persistence.current()) == 1
                      or vim.fn.filereadable(persistence.current({ branch = false })) == 1
                    then
                      persistence.load()
                    else
                      require("telescope.builtin").find_files()
                    end
                  end
                '';
              };
            };
          };
        };
        settings = {
          defaults = {
            prompt_prefix = "   ";
            selection_caret = "  ";
            entry_prefix = "  ";
            sorting_strategy = "ascending";
            layout_config = {
              horizontal = {
                prompt_position = "top";
                preview_width = 0.55;
              };
              width = 0.87;
              height = 0.80;
            };
            path_display = [ "truncate" ];
            preview.treesitter = false;
            history.limit = 500;
            mappings = {
              i = {
                "<M-p>".__raw = ''require("telescope.actions").cycle_history_prev'';
                "<M-n>".__raw = ''require("telescope.actions").cycle_history_next'';
                "<C-k>".__raw = ''require("telescope.actions").move_selection_previous'';
                "<C-j>".__raw = ''require("telescope.actions").move_selection_next'';
                "<C-u>".__raw = ''require("telescope.actions").preview_scrolling_up'';
                "<C-d>".__raw = ''require("telescope.actions").preview_scrolling_down'';
                "<C-q>".__raw =
                  ''require("telescope.actions").send_to_qflist + require("telescope.actions").open_qflist'';
                "<Esc>".__raw = ''require("telescope.actions").close'';
              };
              n = {
                "q".__raw = ''require("telescope.actions").close'';
              };
            };
          };
          pickers = {
            live_grep = {
              prompt_title = "Live grep (Alt-p / Alt-n for history)";
              attach_mappings.__raw = ''
                function()
                  local state = require("telescope.actions.state")
                  require("telescope.actions").close:enhance({
                    pre = function(buf)
                      local picker = state.get_current_picker(buf)
                      state.get_current_history():append(picker:_get_prompt(), picker)
                    end,
                  })
                  return true
                end
              '';
            };
            find_files.find_command = [
              "rg"
              "--files"
              "--hidden"
              "--glob"
              "!**/.git/*"
            ];
            buffers = {
              ignore_current_buffer = true;
              sort_mru = true;
              mappings = {
                i."<C-x>".__raw = ''require("telescope.actions").delete_buffer'';
                n."dd".__raw = ''require("telescope.actions").delete_buffer'';
              };
            };
          };
        };
      };
    };
  };
}
