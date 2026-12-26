-- Self-check. It does not use Node. Run it from the config root:
--   nvim --headless -c "luafile tests/neotest_vitest.lua"
local dir = vim.uv.fs_realpath(vim.fn.tempname():match("(.*)/")) .. "/neotest-vitest-check"
vim.fn.mkdir(dir .. "/node_modules/.bin", "p")

require("nio").run(function()
  require("lazy").load({ plugins = { "neotest" } })
  local adapter = require("neotest_vitest")
  -- Neotest parses in a subprocess that does not load nvim-treesitter. Do the same here.
  require("neotest.lib").subprocess.init()

  -- Use .tsx, because the subprocess does not know its parser.
  local path, report = dir .. "/a.test.tsx", dir .. "/report.json"
  local function write(file, text)
    local f = assert(io.open(file, "w"))
    f:write(text)
    f:close()
  end

  write(
    path,
    table.concat({
      "test.each([", -- 1
      "  1, 2,", -- 2
      "])('adds %i', (n) => {", -- 3
      "  expect(n).toBe(2)", -- 4
      "})", -- 5
      "test('unreported', () => {})", -- 6
      "describe('group', () => { test('inner', () => {}) })", -- 7
      "test(computed, () => {})", -- 8, not in our list
      "test.runIf(x)('conditional', () => {})", -- 9
      "describe.skipIf(x)('maybe', () => {", -- 10
      "  test('child', () => {})", -- 11
      "})", -- 12
    }, "\n")
  )
  write(dir .. "/node_modules/.bin/vitest", "")

  local tree = adapter.discover_positions(path)
  local adds, unreported = path .. "::adds %i", path .. "::unreported"
  assert(tree and tree:get_key(adds), "the adapter must find tests in .tsx files")
  assert(tree:get_key(path .. "::group::inner"), "a describe must contain its tests")

  local function target(id)
    return adapter.build_spec({ tree = tree:get_key(id) }).command[3]
  end
  assert(target(adds) == path .. ":3", "the target must be the line of the title, not the start of .each([")
  assert(target(path .. "::group") == path, "a describe must run the full file")
  assert(target(path .. "::conditional") == path, "a conditional test must run the full file")
  assert(target(path .. "::maybe::child") == path, "a test in a conditional describe must run the full file")

  local function results(files, code)
    local failed = 0
    for _, file in ipairs(files) do
      file.name = path
      for _, row in ipairs(file.assertionResults) do
        failed = failed + (row.status == "failed" and 1 or 0)
      end
    end
    write(report, vim.json.encode({ testResults = files, numFailedTests = failed }))
    return adapter.results({ context = { report = report } }, { code = code }, tree)
  end
  local function row(title, status, line, messages)
    return { title = title, status = status, location = { line = line, column = 1 }, failureMessages = messages or {} }
  end

  local boom = "\27[31mboom\27[39m\n at " .. path .. ":4:3"
  local r = results({
    {
      status = "failed",
      message = "",
      assertionResults = { row("adds 1", "failed", 3, { boom }), row("adds 2", "passed", 3) },
    },
    { status = "passed", message = "", assertionResults = { row("adds 1", "passed", 3), row("adds 2", "passed", 3) } },
  }, 1)
  assert(r[adds].status == "failed", "a passing row or project must not hide a failing one")
  assert(r[adds].errors[1].line == 3, "the error must be on the line that failed (the first line is 0)")
  assert(not r[adds].errors[1].message:find("\27"), "the error must not contain color codes")
  assert(r[unreported].status == "skipped", "a test without a result must not show as passed")

  r = results({ { status = "passed", message = "", assertionResults = { row("adds 1", "passed", 3, { boom }) } } }, 0)
  assert(r[adds].status == "passed" and not r[adds].errors, "a test that passes on a retry must not have errors")

  r = results({ { status = "failed", message = "", assertionResults = { row("computed", "failed", 8, { boom }) } } }, 1)
  assert(r[path].status == "failed", "if a test that is not in our list fails, the file must fail")
  assert(r[path .. "::group::inner"].status == "skipped", "that failure must not show on a different test")

  r = results({ { status = "passed", message = "", assertionResults = { row("adds 1", "passed", 3) } } }, 1)
  assert(r[path].status == "failed", "if Vitest fails but no test fails, the file must fail")

  r = results({ { status = "failed", message = "import error", assertionResults = {} } }, 1)
  assert(
    r[adds].status == "failed" and r[unreported].status == "failed",
    "if a file does not load, all its tests must fail"
  )
end, function(ok, err)
  vim.schedule(function()
    vim.fs.rm(dir, { recursive = true, force = true })
    print(ok and "ok\n" or err)
    vim.cmd(ok and "qa!" or "cq")
  end)
end)
