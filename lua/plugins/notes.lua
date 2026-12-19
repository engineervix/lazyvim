-- nb notes (~/.nb): daily log, find, grep, and sync on save.
-- <leader>j ("journal") because LazyVim uses <leader>n for notifications.
--
-- The daily log matches nb's `daily` plugin as set up in ~/.nbrc:
-- NB_DAILY_FOLDER="daily" and NB_DAILY_TIMESTAMP_FORMAT="+%H:%M %Z",
-- so `nb daily` and <leader>jj write to the same file in the same format.
-- Absolute, symlinks resolved, no trailing slash, so the autocmd pattern matches.
local nb_dir = vim.fs.normalize(vim.fn.resolve(vim.fn.fnamemodify(vim.env.NB_DIR or "~/.nb", ":p")))

-- Open today's log in the current notebook (like `nb daily`), add a
-- "## HH:MM TZ" heading at the bottom, start typing.
local function daily_note()
  local ok, current = pcall(vim.fn.readfile, nb_dir .. "/.current", "", 1)
  local notebook = ok and current[1]
  if not notebook or notebook == "" then
    vim.notify("nb isn't set up: no current notebook in " .. nb_dir, vim.log.levels.WARN)
    return
  end
  local dir = nb_dir .. "/" .. notebook .. "/daily"
  vim.fn.mkdir(dir, "p")
  vim.cmd.edit(vim.fn.fnameescape(dir .. "/" .. os.date("%Y%m%d") .. ".md"))

  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local heading = "## " .. os.date("%H:%M %Z")
  local last_heading
  for i = #lines, 1, -1 do
    if lines[i]:match("^## ") then
      last_heading = lines[i]
      break
    end
  end
  if #lines == 1 and lines[1] == "" then
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "# Daily " .. os.date("%Y-%m-%d"), "", heading, "", "" })
  elseif last_heading == heading then
    -- Same minute as the last entry: keep writing under its heading.
    if lines[#lines] ~= "" then
      vim.api.nvim_buf_set_lines(0, -1, -1, false, { "", "" })
    end
  else
    local add = lines[#lines] == "" and { heading, "", "" } or { "", heading, "", "" }
    vim.api.nvim_buf_set_lines(0, -1, -1, false, add)
  end
  vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(0), 0 })
  vim.cmd.startinsert()
end

-- :NbDaily opens the log from outside Neovim: `nbd` in zsh, and a floating
-- window on SUPER+N (Hyprland) or Caps+N (AeroSpace).
vim.api.nvim_create_user_command("NbDaily", daily_note, { desc = "Daily Log (nb)" })

-- One `nb <notebook>:sync` at a time per notebook: overlapping runs fight over
-- git and report false failures. A save during a run queues one more run.
-- The timeout is needed: when nb has to reconcile its index, it then waits
-- for a clean `git status`, forever if a save lands meanwhile (nb 7.25.5).
-- The queue is per Neovim instance: a second one (the SUPER+N window) can
-- sync the same notebook at once and share its log. Rare, and the next sync
-- catches up; a lock file would fix it if false failures show up.
local sync_timeout_s = 30
local syncing = {} -- notebook -> "running" | "pending"

-- Run nb in the background with a watchdog in the same shell, so the time
-- limit still holds after Neovim exits. Exits 124 when the watchdog fired
-- (124: "killed for taking too long", as GNU `timeout` and vim.system use it).
-- Neovim started outside a shell (SUPER+N, rofi) has no SSH_AUTH_SOCK, since
-- keychain sets it up in .zshrc, so ssh would ask for the key's passphrase.
-- Load the agent from keychain's file instead.
local sync_sh = [[
kc="$HOME/.keychain/$(uname -n)-sh"
[ -n "$SSH_AUTH_SOCK" ] || [ ! -r "$kc" ] || . "$kc"
nb "$1:sync" >"$2" 2>&1 & pid=$!
(sleep "$3"; kill "$pid" 2>/dev/null) & dog=$!
wait "$pid"; rc=$?
kill "$dog" 2>/dev/null || rc=124
exit "$rc"
]]

local function sync(notebook)
  if syncing[notebook] then
    syncing[notebook] = "pending"
    return
  end
  syncing[notebook] = "running"
  -- detach: no controlling terminal, so an ssh prompt fails instead of hanging,
  -- and the sync outlives Neovim after :wq. Output goes to a file, not a pipe:
  -- a pipe closes when Neovim exits, and nb dies on its next write. Not
  -- tempname(): Neovim deletes its temp folder on exit. One run per notebook
  -- at a time, so one log file per notebook.
  local log = vim.fn.stdpath("state") .. "/nb-sync-" .. notebook .. ".log"
  local cmd = { "sh", "-c", sync_sh, "sh", notebook, log, tostring(sync_timeout_s) }
  -- No stdout/stderr pipes: output is in the log, and the watchdog's leftover
  -- sleep would hold a pipe open and delay this callback by up to 30s.
  vim.system(cmd, { detach = true, stdout = false, stderr = false }, function(res)
    vim.schedule(function()
      -- 124: killed by the timeout. Fine if another sync is queued to catch up.
      if res.code ~= 0 and not (res.code == 124 and syncing[notebook] == "pending") then
        local ok, lines = pcall(vim.fn.readfile, log)
        local out = (ok and table.concat(lines, "\n") or ""):gsub("\27%[[%d;]*m", "")
        vim.notify("nb " .. notebook .. ":sync failed\n" .. out, vim.log.levels.WARN)
      end
      local again = syncing[notebook] == "pending"
      syncing[notebook] = nil
      if again then
        sync(notebook)
      end
    end)
  end)
end

-- nb only commits and pushes when an nb command runs, so sync after saving a
-- note here. `*` in autocmd patterns also matches "/".
vim.api.nvim_create_autocmd("BufWritePost", {
  group = vim.api.nvim_create_augroup("nb_sync", { clear = true }),
  pattern = nb_dir .. "/*.md",
  callback = function(ev)
    local notebook = ev.match:sub(#nb_dir + 2):match("^([^/]+)/")
    if notebook and vim.fn.executable("nb") == 1 then
      sync(notebook)
    end
  end,
})

return {
  {
    "snacks.nvim",
    keys = {
      { "<leader>jj", daily_note, desc = "Daily Log (nb)" },
      -- hidden = false keeps nb's .index files and .git out of the results
      { "<leader>jf", function() Snacks.picker.files({ cwd = nb_dir, hidden = false }) end, desc = "Find Notes" },
      { "<leader>jg", function() Snacks.picker.grep({ cwd = nb_dir, hidden = false }) end, desc = "Grep Notes" },
    },
  },
  {
    "folke/which-key.nvim",
    optional = true,
    opts = {
      spec = {
        { "<leader>j", group = "notes" },
      },
    },
  },
}
