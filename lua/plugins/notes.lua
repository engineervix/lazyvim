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
  if #lines == 1 and lines[1] == "" then
    vim.api.nvim_buf_set_lines(0, 0, -1, false, { "# Daily " .. os.date("%Y-%m-%d"), "", heading, "", "" })
  else
    local add = lines[#lines] == "" and { heading, "", "" } or { "", heading, "", "" }
    vim.api.nvim_buf_set_lines(0, -1, -1, false, add)
  end
  vim.api.nvim_win_set_cursor(0, { vim.api.nvim_buf_line_count(0), 0 })
  vim.cmd.startinsert()
end

-- One `nb <notebook>:sync` at a time per notebook: overlapping runs fight over
-- git and report false failures. A save during a run queues one more run.
-- The timeout is needed: when nb has to reconcile its index, it then waits
-- for a clean `git status`, forever if a save lands meanwhile (nb 7.25.5).
local sync_timeout_ms = 30000
local syncing = {} -- notebook -> "running" | "pending"

local function sync(notebook)
  if syncing[notebook] then
    syncing[notebook] = "pending"
    return
  end
  syncing[notebook] = "running"
  -- detach: no controlling terminal, so an ssh prompt fails instead of hanging
  local opts = { text = true, detach = true, timeout = sync_timeout_ms }
  vim.system({ "nb", notebook .. ":sync" }, opts, function(res)
    vim.schedule(function()
      -- 124: killed by the timeout. Fine if another sync is queued to catch up.
      if res.code ~= 0 and not (res.code == 124 and syncing[notebook] == "pending") then
        local out = (res.stderr ~= "" and res.stderr or res.stdout or ""):gsub("\27%[[%d;]*m", "")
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
