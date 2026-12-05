{
  config,
  lib,
  ...
}:
let
  cfg = config.custom.neovim;
in
{
  config = lib.mkIf cfg.enable {
    programs.nixvim.extraConfigLua = ''
      do
        local autocmd = vim.api.nvim_create_autocmd
        local augroup = vim.api.nvim_create_augroup

        local general = augroup("GeneralSettings", { clear = true })

        autocmd("TextYankPost", {
          group = general,
          desc = "Highlight on yank",
          callback = function()
            vim.hl.on_yank({ higroup = "Visual", timeout = 200 })
          end,
        })

        autocmd("BufReadPost", {
          group = general,
          desc = "Restore cursor position",
          callback = function(ev)
            local mark = vim.api.nvim_buf_get_mark(ev.buf, '"')
            local lcount = vim.api.nvim_buf_line_count(ev.buf)
            if mark[1] > 0 and mark[1] <= lcount then
              pcall(vim.api.nvim_win_set_cursor, 0, mark)
            end
          end,
        })

        autocmd("FocusGained", {
          group = general,
          desc = "Check for file changes",
          command = "checktime",
        })

        autocmd("BufEnter", {
          group = general,
          desc = "Refresh files changed outside the editor",
          callback = function(ev)
            if vim.bo[ev.buf].buftype == "" and not vim.bo[ev.buf].modified then
              vim.cmd.checktime(tostring(ev.buf))
            end
          end,
        })

        autocmd("VimResized", {
          group = general,
          desc = "Resize splits on window resize",
          callback = function()
            local current_tab = vim.fn.tabpagenr()
            vim.cmd("tabdo wincmd =")
            vim.cmd("tabnext " .. current_tab)
          end,
        })

        autocmd("BufWritePre", {
          group = general,
          desc = "Create parent directories on save",
          callback = function(ev)
            if ev.match:match("^%w%w+:[\\/][\\/]") then
              return
            end
            local file = vim.uv.fs_realpath(ev.match) or ev.match
            vim.fn.mkdir(vim.fn.fnamemodify(file, ":p:h"), "p")
          end,
        })

        local filetype = augroup("FileTypeSettings", { clear = true })

        autocmd("FileType", {
          group = filetype,
          desc = "2-space indent for web/config files",
          pattern = {
            "xml", "html", "xhtml", "css", "scss", "javascript", "typescript",
            "yaml", "lua", "javascriptreact", "typescriptreact", "nix", "json",
            "svelte", "vue", "markdown",
          },
          callback = function()
            vim.opt_local.shiftwidth = 2
            vim.opt_local.tabstop = 2
          end,
        })

        autocmd("FileType", {
          group = filetype,
          desc = "4-space indent for C/C++",
          pattern = { "c", "cpp", "objc", "objcpp", "cuda" },
          callback = function()
            vim.opt_local.shiftwidth = 4
            vim.opt_local.tabstop = 4
            vim.opt_local.expandtab = true
            vim.opt_local.cinoptions = ":0,l1,g0,N-s,E-s,(0,w1,Ws"
          end,
        })

        autocmd("FileType", {
          group = filetype,
          desc = "Enable wrap for prose",
          pattern = { "markdown", "text", "gitcommit" },
          callback = function()
            vim.opt_local.wrap = true
            vim.opt_local.linebreak = true
            vim.opt_local.spell = true
          end,
        })

        local function is_scratch_edit(path)
          if path == "" then
            return false
          end
          path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p"))
          for _, dir in ipairs({ "/tmp", vim.env.TMPDIR or "", vim.env.XDG_RUNTIME_DIR or "" }) do
            if dir and dir ~= "" then
              dir = vim.fs.normalize(dir)
              if path:sub(1, #dir + 1) == dir .. "/" then
                return true
              end
            end
          end
          return path:match("/%.git/[%u_]+_EDITMSG$") ~= nil
            or path:match("/%.git/rebase%-merge/git%-rebase%-todo$") ~= nil
        end

        autocmd("VimEnter", {
          group = general,
          desc = "Do not overwrite the project session from a scratch edit",
          callback = function()
            local args = vim.fn.argv()
            if #args == 0 then
              return
            end
            for _, arg in ipairs(args) do
              if not is_scratch_edit(arg) then
                return
              end
            end
            require("persistence").stop()
          end,
        })

        autocmd("VimEnter", {
          group = general,
          desc = "Restore this editor when Zellij resurrects its pane",
          callback = function()
            local pane = vim.env.ZELLIJ_PANE_ID
            local session = vim.env.ZELLIJ_SESSION_NAME
            if not pane or not session or vim.env.NVIM or vim.env.TMUX or vim.fn.has("ttyin") == 0
              or vim.tbl_contains(vim.v.argv, "-R") or vim.tbl_contains(vim.v.argv, "-M")
              or #vim.api.nvim_list_uis() == 0 or not require("persistence").active()
              or vim.fn.executable("zellij") == 0 then
              return
            end

            local dir = vim.fn.stdpath("state") .. "/zellij-sessions"
            vim.fn.mkdir(dir, "p", 448)
            local path = vim.v.this_session
            local restored = vim.fs.dirname(path) == dir
            if not restored then
              local fd, name = vim.uv.fs_mkstemp(dir .. "/pane-XXXXXX")
              if not fd then return end
              vim.uv.fs_close(fd)
              path = name
            end
            local temporary = path .. "." .. vim.fn.getpid()
            local function checkpoint()
              local options = vim.o.sessionoptions
              local current = vim.v.this_session
              vim.opt.sessionoptions:remove("terminal")
              local ok = pcall(vim.cmd.mksession, { args = { vim.fn.fnameescape(temporary) }, bang = true })
              vim.o.sessionoptions = options
              vim.v.this_session = current
              return ok and vim.uv.fs_rename(temporary, path)
            end

            if not checkpoint() then
              if not restored then vim.uv.fs_unlink(path) end
              return
            end
            local action = { "zellij", "action", "set-resurrect-command", "--pane-id", pane }
            local command = vim.list_extend(vim.deepcopy(action), { "--cwd", vim.fn.getcwd(), "--", "nvim", "-S", path })
            if vim.system(command):wait(1500).code ~= 0 then
              if not restored then vim.uv.fs_unlink(path) end
              return
            end

            local pending = false
            local closing = false
            local last_save = vim.uv.now()
            autocmd({ "BufWinEnter", "BufWritePost", "WinClosed", "TabEnter", "DirChanged", "CursorHold", "FocusLost" }, {
              group = general,
              callback = function(ev)
                if pending then return end
                if ev.event == "CursorHold" and vim.uv.now() - last_save < 15000 then return end
                pending = true
                vim.defer_fn(function()
                  pending = false
                  if not closing and checkpoint() then last_save = vim.uv.now() end
                end, 1000)
              end,
            })
            autocmd("VimLeavePre", {
              group = general,
              callback = function()
                closing = true
                checkpoint()
                local cleared = vim.system(vim.list_extend(action, { "--clear" })):wait(1500)
                if not restored and cleared.code == 0 and vim.v.dying == 0 then vim.uv.fs_unlink(path) end
              end,
            })
          end,
        })

        autocmd({ "BufReadPost", "BufNewFile" }, {
          group = general,
          desc = "Scratch edits: soft wrap, no autoformat",
          callback = function(ev)
            if is_scratch_edit(ev.match) then
              vim.b[ev.buf].disable_autoformat = true
              vim.opt_local.wrap = true
              vim.opt_local.linebreak = true
            end
          end,
        })

        autocmd("FileType", {
          group = filetype,
          desc = "Close with q",
          pattern = { "help", "man", "qf", "lspinfo", "checkhealth", "notify", "startuptime" },
          callback = function(ev)
            vim.bo[ev.buf].buflisted = false
            vim.keymap.set("n", "q", "<cmd>close<CR>", { buffer = ev.buf, silent = true })
          end,
        })

        local terminal = augroup("TerminalSettings", { clear = true })

        autocmd("TermOpen", {
          group = terminal,
          desc = "Terminal settings",
          callback = function()
            vim.opt_local.number = false
            vim.opt_local.relativenumber = false
            vim.opt_local.signcolumn = "no"
          end,
        })
      end
    '';
  };
}
