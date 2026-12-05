local root = vim.fn.tempname()
vim.env.CLAUDE_CONFIG_DIR = root .. "/unused"
local cc = require("claudecode")
local terminal = require("claudecode.terminal")
cc.setup({ auto_start = false, terminal = { provider = "none" } })
local names = { "work-test", "personal-test" }
local profiles = {}
for i, name in ipairs(names) do
  local dir = root .. "/" .. name
  vim.fn.mkdir(dir, "p")
  local executable = dir .. "/launcher"
  vim.fn.writefile(
    { "#!" .. vim.fn.exepath("sh"), 'printf "%s\\n" "$CLAUDE_CODE_SSE_PORT" "$@" > "$0.log"', "exec cat" },
    executable
  )
  assert(vim.uv.fs_chmod(executable, 448))
  profiles[i] = { name = name, desc = "Test", command = executable, configDir = dir }
end
vim.g.claude_variants = profiles
dofile(vim.fs.joinpath(vim.fs.dirname(debug.getinfo(1, "S").source:sub(2)), "claude-profiles.lua"))
local prompts = 0
vim.ui.select = function(_, _, cb)
  prompts = prompts + 1
  cb(nil)
end
vim.cmd.ClaudeCode()
assert(not cc.state.server and not terminal.get_active_terminal_bufnr())

require("telescope").setup({})
require("telescope").load_extension("ui-select")
local file = root .. "/file with spaces"
vim.fn.writefile({ "first", "second", "third", "fourth" }, file)
vim.cmd.edit(file)
vim.cmd.normal({ "2GVj", bang = true })
vim.cmd.ClaudeCodeSend()
local prompt = vim.api.nvim_get_current_buf()
assert(vim.bo.filetype == "TelescopePrompt")
assert(vim.wait(2000, function()
  return require("telescope.actions.state").get_selected_entry() ~= nil
end))
require("telescope.actions").select_default(prompt)
assert(vim.wait(2000, function()
  return #cc.state.mention_queue > 0
end))
local mention = cc.state.mention_queue[1]
assert(mention.file_path == file and mention.start_line == 1 and mention.end_line == 2)

local function verify_launch(i)
  local profile = profiles[i]
  assert(
    vim.wait(2000, function()
      return vim.fn.getfsize(profile.command .. ".log") > 0
    end),
    "launcher did not run: " .. profile.name
  )
  local log = vim.fn.readfile(profile.command .. ".log")
  assert(log[1] == tostring(cc.state.port), "wrong port")
  local lock = profile.configDir .. "/ide/" .. log[1] .. ".lock"
  assert(vim.json.decode(table.concat(vim.fn.readfile(lock))).authToken == cc.state.auth_token)
  return lock, log
end
local lock = verify_launch(1)
vim.cmd.ClaudeCodeClose()
vim.fn.delete(profiles[1].command .. ".log")
vim.cmd("ClaudeCode --resume")
local _, log = verify_launch(1)
assert(log[2] == "--resume")
local buf = terminal.get_active_terminal_bufnr()
vim.cmd.ClaudeCode()
vim.cmd.ClaudeCodeFocus()
assert(terminal.get_active_terminal_bufnr() == buf)
vim.ui.select = function(items, _, cb)
  prompts = prompts + 1
  cb(items[2])
end
vim.fn.confirm = function()
  return 1
end
vim.cmd.ClaudeCodeProfile()
assert(terminal.get_active_terminal_bufnr() == buf and vim.fn.filereadable(lock) == 1)
vim.fn.confirm = function()
  return 2
end
vim.cmd.ClaudeCodeProfile()
local new_lock = verify_launch(2)
assert(vim.fn.filereadable(lock) == 0 and terminal.get_active_terminal_bufnr() ~= buf)
vim.cmd.ClaudeCodeClose()
vim.cmd.ClaudeCodeStop()
assert(vim.fn.filereadable(new_lock) == 0)
vim.cmd.ClaudeCodeStart()
assert(cc.state.server and prompts == 3)
cc.stop()
vim.fn.delete(root, "rf")
print("Claude profile integration passed")
