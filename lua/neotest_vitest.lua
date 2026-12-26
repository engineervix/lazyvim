-- Neotest adapter for Vitest. It replaces neotest-vitest, which finds tests by title.
-- That method does not work for `test.each`, because "adds %i" is not equal to "adds 1".
-- This adapter finds tests by source line.
-- Limits: all rows of a `test.each` share one entry. The adapter does not support debugging (DAP).
-- Self-check: tests/neotest_vitest.lua
local lib = require("neotest.lib")
local nio = require("nio")

local M = { name = "vitest" }

M.root = lib.files.match_root_pattern("package.json")

function M.filter_dir(name)
  return name ~= "node_modules"
end

-- Vitest reports real paths. Neotest can give a path that contains a symlink.
local function realpath(path)
  return vim.uv.fs_realpath(path) or path
end

local function vitest_bin(path)
  return vim.fs.find("node_modules/.bin/vitest", { path = path, upward = true })[1]
end

function M.is_test_file(path)
  local matches = path:match("%.test%.[cm]?[jt]sx?$") or path:match("%.spec%.[cm]?[jt]sx?$")
  return matches ~= nil and vitest_bin(vim.fs.dirname(path)) ~= nil
end

local query = [[
  (call_expression
    function: (_) @fn (#match? @fn "\\v^((test|it)\\.)?(describe|suite)>")
    arguments: (arguments . [(string) (template_string)] @namespace.name) @args) @namespace.definition

  (call_expression
    function: (_) @fn (#match? @fn "\\v^(test|it)>") (#not-match? @fn "\\v\\.(extend|override)$|^(test|it)\\.(describe|suite)>")
    arguments: (arguments . [(string) (template_string)] @test.name) @args) @test.definition
]]

-- This is a string because neotest parses in a subprocess, and a subprocess cannot receive functions.
-- `line` is the line that Vitest reports: the "(" before the title, not the start of a multi-line `.each([`.
-- If a line filter gives a wrong result, `line` is nil and the full file runs:
-- - For skip, skipIf, runIf and todo, the filter runs tests that Vitest must skip.
-- - shortcut: for test.each`table`, Vitest reports the wrong line. Remove this case when Vitest corrects the line.
local build_position = [[function(path, source, nodes)
  local kind = nodes["test.name"] and "test" or "namespace"
  local text = vim.treesitter.get_node_text
  local fn = text(nodes.fn, source)
  local whole_file = fn:sub(-1) == "`" or fn:find("%.skip") or fn:find("%.runIf") or fn:find("%.todo")
  return {
    type = kind,
    path = path,
    name = text(nodes[kind .. ".name"], source):sub(2, -2),
    range = { nodes[kind .. ".definition"]:range() },
    line = not whole_file and nodes.args:start() + 1 or nil,
  }
end]]

function M.discover_positions(path)
  -- The subprocess does not load nvim-treesitter, which connects these filetypes to their parsers.
  if lib.subprocess.enabled() then
    lib.subprocess.call("vim.treesitter.language.register", { "tsx", "typescriptreact" })
    lib.subprocess.call("vim.treesitter.language.register", { "javascript", "javascriptreact" })
  end
  return lib.treesitter.parse_positions(path, query, { build_position = build_position })
end

function M.build_spec(args)
  local pos = args.tree:data()
  local dir = pos.type == "dir" and pos.path or vim.fs.dirname(pos.path)
  local bin = vitest_bin(dir)
  if not bin then
    return -- Then neotest runs each file separately. This finds the Vitest of each package in a monorepo.
  end

  local target = realpath(pos.path)
  if pos.type == "dir" then
    target = target .. "/"
  elseif pos.type == "test" then -- For a describe, a line filter also runs its skipped tests.
    local line = pos.line
    for parent in args.tree:iter_parents() do
      if parent:data().type == "namespace" and not parent:data().line then
        line = nil
      end
    end
    target = line and target .. ":" .. line or target
  end

  -- shortcut: `reporters: [["json", { outputFile }]]` in the project config overrides --outputFile.
  -- Then all tests show as failed. If this occurs, use the top-level `outputFile` in that config.
  local report = nio.fn.tempname() .. ".json"
  local command = {
    bin,
    "run",
    target,
    "--includeTaskLocation",
    "--reporter=verbose",
    "--reporter=json",
    "--outputFile=" .. report,
  }
  return {
    command = vim.list_extend(command, args.extra_args or {}),
    cwd = vim.fs.root(dir, function(name)
      return name:match("^vite%.config%.") or name:match("^vitest%.config%.")
    end) or vim.fs.root(dir, "package.json"),
    context = { report = report },
  }
end

-- Returns the innermost test that contains the line. The first line is 1.
local function test_at(tests, line)
  local found
  for _, pos in ipairs(tests) do
    if pos.range[1] < line and line <= pos.range[3] + 1 and (not found or pos.range[1] >= found.range[1]) then
      found = pos
    end
  end
  return found
end

local rank = { skipped = 1, passed = 2, failed = 3 }

function M.results(spec, process, tree)
  local ok, report = pcall(function()
    return vim.json.decode(lib.files.read(spec.context.report), { luanil = { object = true } })
  end)
  if not ok then
    return {} -- Then neotest marks all tests as failed and shows the Vitest output.
  end

  local files = {}
  for _, file in ipairs(report.testResults) do
    files[file.name] = files[file.name] or {}
    table.insert(files[file.name], file) -- one entry for each project
  end

  local results, tests = {}, {}
  for _, pos in tree:iter() do
    if pos.type == "test" then
      tests[pos.path] = tests[pos.path] or {}
      table.insert(tests[pos.path], pos)
      -- Set a status for each test. If a test has no status, neotest uses the status of its parent: a false pass.
      results[pos.id] = { status = "skipped" }
    elseif pos.type == "file" then
      for _, file in ipairs(files[realpath(pos.path)] or {}) do
        -- The failed test is possibly not in our list, for example a test with a computed title.
        if file.status == "failed" then
          results[pos.id] = { status = "failed" }
        end
      end
    end
  end

  for path, positions in pairs(tests) do
    for _, file in ipairs(files[realpath(path)] or {}) do
      -- This message is an error outside the tests, for example an import that failed.
      if file.status == "failed" and (file.message or "") ~= "" then
        for _, pos in ipairs(positions) do
          results[pos.id] = { status = "failed", short = file.message, errors = { { message = file.message } } }
        end
      end

      for _, row in ipairs(file.assertionResults) do
        local pos = row.location and test_at(positions, row.location.line)
        if pos then
          local result = results[pos.id]
          local status = rank[row.status] and row.status or "skipped" -- Vitest also reports "pending" and "todo".
          if rank[status] > rank[result.status] then
            result.status = status
          end
          for _, message in ipairs(status == "failed" and row.failureMessages or {}) do
            message = message:gsub("\27%[[%d;]*m", "") -- Remove the color codes.
            local line = message:match(vim.pesc(file.name) .. ":(%d+):%d+")
            result.errors = result.errors or {}
            table.insert(result.errors, {
              message = row.title .. ": " .. message,
              line = (tonumber(line) or row.location.line) - 1,
            })
            result.short = (result.short and result.short .. "\n" or "") .. row.title .. ": " .. message
          end
        end
      end
    end
  end

  -- Vitest failed, but no test failed. The cause is a hook, an unhandled error, a crash, or a test that was not found.
  local root = tree:data().id
  local result = results[root]
  if process.code ~= 0 and report.numFailedTests == 0 and (not result or result.status == "skipped") then
    results[root] = { status = "failed" }
  end
  return results
end

return M
