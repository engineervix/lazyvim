-- wrap long lines in the picker's file preview pane
-- (picker.win.preview is passed through to Snacks.win, see
-- snacks.nvim lua/snacks/picker/core/preview.lua)
return {
  {
    "snacks.nvim",
    opts = {
      picker = {
        -- show hidden files by default (<a-h>/H toggles them off); ignored stays
        -- off, toggle with <a-i>/I. explorer is the exception: hidden + ignored.
        -- sources inherit this unless they set their own (files does), so
        -- files is repeated below. .git/.DS_Store stay excluded.
        -- explorer matches globs against absolute paths, hence "**/"
        hidden = true,
        sources = {
          files = { hidden = true, exclude = { ".git", ".DS_Store" } },
          grep = { exclude = { ".git", ".DS_Store" } },
          grep_word = { exclude = { ".git", ".DS_Store" } },
          explorer = { hidden = true, ignored = true, exclude ={ "**/.git", "**/.DS_Store" } },
        },
        -- shrink the margin around the default float (stock: 0.8 x 0.8, see
        -- https://github.com/folke/snacks.nvim/blob/882c996c/lua/snacks/picker/config/layouts.lua#L5-L10)
        layouts = {
          default = { layout = { width = 0.9, height = 0.9 } },
        },
        win = {
          preview = {
            wo = { wrap = true, linebreak = true, breakindent = true },
          },
        },
      },
      -- <leader>gB / gY need a url_patterns entry for the remote's host, else they
      -- fall back to the repo home page. Keys are Lua patterns matched against the
      -- https URL, so no hostname is hard-coded here.
      gitbrowse = {
        -- local Gitea: SSH remote ssh://git@<ip>:<port>/<owner>/<repo>.git is served
        -- by Caddy at http://<ip>/gitea/<owner>/<repo>. Insert (don't replace) so
        -- the default remote_patterns stay.
        config = function(opts)
          table.insert(opts.remote_patterns, 1, { "^ssh://git@([%d%.]+):%d+/(.*)%.git$", "https://%1/gitea/%2" })
        end,
        -- TODO: snacks forces https:// on the repo URL (folke/snacks.nvim#2954, fix in
        -- #2955) but the local Gitea serves plain http. Drop this (and the same gsub in the
        -- <leader>gY override, lua/config/keymaps.lua) once the local Gitea instance is
        -- configured to serve https.
        open = function(url)
          vim.ui.open((url:gsub("^https://([%d%.]+/gitea/)", "http://%1")))
        end,
        url_patterns = {
          -- local Gitea behind a /gitea/ path prefix
          ["^https://[%d%.]+/gitea/"] = {
            branch = "/src/branch/{branch}",
            file = "/src/branch/{branch}/{file}#L{line_start}-L{line_end}",
            permalink = "/src/commit/{commit}/{file}#L{line_start}-L{line_end}",
            commit = "/commit/{commit}",
          },
          -- self-hosted GitLab on a "git.<domain>" host
          ["^https://git%."] = {
            branch = "/-/tree/{branch}",
            file = "/-/blob/{branch}/{file}#L{line_start}-{line_end}",
            permalink = "/-/blob/{commit}/{file}#L{line_start}-{line_end}",
            commit = "/-/commit/{commit}",
          },
        },
      },
    },
  },
}
