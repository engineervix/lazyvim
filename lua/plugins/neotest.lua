return {
  {
    "nvim-neotest/neotest",
    opts = {
      -- If the root has no Vitest, a directory run starts one process for each file. Run them one at a time.
      -- This setting applies to all adapters.
      running = { concurrent = false },
      adapters = {
        ["neotest_vitest"] = {}, -- local adapter: lua/neotest_vitest.lua
      },
    },
  },
}
