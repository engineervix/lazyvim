-- I'm adding DiffBandit next to diffview-plus, to compare the two.
-- Normal-mode keys mirror diffview with an extra `x`: gv -> gxv, gR -> gxR,
-- gV -> gxV. There is no visual-mode line history like diffview's x-mode gV.
-- Keep one when the trial ends and delete the other.
-- Pure Lua: the optional Rust core (`:DiffBandit native install`) is not built.

-- Branch review against the merge-base, like <leader>gR in diffview.lua. --base
-- compares a revision with the working tree, so the right pane stays editable
-- (diffview needs --imply-local for that). DiffBandit takes the repo from the
-- current buffer, so run merge-base there too, not in Neovim's cwd.
local function review_branch()
  vim.ui.input({ prompt = "Review base: ", default = "origin/HEAD" }, function(input)
    if not input or input == "" then
      return
    end
    local dir = vim.fn.expand("%:p:h")
    if vim.fn.isdirectory(dir) == 0 then
      dir = vim.fn.getcwd()
    end
    -- vim.system keeps stderr apart, so a git warning never becomes the SHA.
    local res = vim.system({ "git", "-C", dir, "merge-base", input, "HEAD" }, { text = true }):wait()
    if res.code ~= 0 then
      vim.notify(vim.trim(res.stderr), vim.log.levels.ERROR)
      return
    end
    vim.cmd("DiffBandit git --base " .. vim.trim(res.stdout))
  end)
end

-- File history. An absolute path works whatever Neovim's cwd is: DiffBandit runs
-- `git -C <repo root> log`, which would read a cwd-relative path from the root.
local function file_history()
  local file = vim.api.nvim_buf_get_name(0)
  if file == "" or vim.bo.buftype ~= "" then
    vim.notify("DiffBandit: buffer has no file", vim.log.levels.WARN)
    return
  end
  vim.cmd({ cmd = "DiffBandit", args = { "log", "--", file } })
end

return {
  {
    "CoreyKaylor/diffbandit.nvim",
    cmd = { "DiffBandit", "DiffBanditLaunch" },
    keys = {
      { "<leader>gx", "", desc = "+diffbandit (trial)" },
      { "<leader>gxv", "<cmd>DiffBandit git<cr>", desc = "DiffBandit (working tree)" },
      { "<leader>gxV", file_history, desc = "DiffBandit file history" },
      { "<leader>gxR", review_branch, desc = "DiffBandit review (MR/PR)" },
    },
    opts = {},
  },
}
