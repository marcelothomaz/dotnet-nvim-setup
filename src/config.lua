lvim.builtin.treesitter.ensure_installed = { "c_sharp", "lua", "json" }

-- Plugins
lvim.plugins = {
  { "seblyng/roslyn.nvim" }, -- Roslyn LSP
  { "ray-x/lsp_signature.nvim" },     -- floating signatures
  { "glepnir/lspsaga.nvim", branch = "main" }, -- UI for LSP
  { "j-hui/fidget.nvim", tag = "legacy" }, -- LSP progress
  { "rcarriga/nvim-dap-ui" }, -- Debugger UI
  { "nvim-tree/nvim-web-devicons", lazy = true},
  { "folke/trouble.nvim", dependencies = { "nvim-tree/nvim-web-devicons" }, opts = {}}, -- lazy-load on command
  {
    "artemave/workspace-diagnostics.nvim",
    dependencies = { "neovim/nvim-lspconfig" },
    event = "LspAttach",
    config = function()
      require("workspace-diagnostics").setup()
    end,
  },
  {
    "GustavEikaas/easy-dotnet.nvim",
    dependencies = { "nvim-lua/plenary.nvim", "nvim-telescope/telescope.nvim" },
    config = function()
      require("easy-dotnet").setup()
    end,
  },
}

-- dotnet dap setup
--
local function rebuild_project(path)
  local Job = require("plenary.job")
  Job:new({
    command = "dotnet",
    args = { "build", path },
    on_start = function()
      vim.schedule(function()
        vim.notify("Building project...", vim.log.levels.INFO)
      end)
    end,
    on_exit = function(j, return_val)
      vim.schedule(function()
        if return_val == 0 then
          vim.notify("Build succeeded!", vim.log.levels.INFO)
        else
          vim.notify("Build failed!", vim.log.levels.ERROR)
        end
      end)
    end,
  }):sync()  -- or :start() if async
end

table.insert(lvim.plugins, {
  "mfussenegger/nvim-dap",
  config = function()
    local dap = require("dap")

    -- Keymaps for controlling the debugger
    local keymap = vim.keymap.set
    keymap("n", "q", function() dap.terminate(); dap.clear_breakpoints() end, { desc = "Terminate and clear breakpoints" })
    keymap("n", "<F5>", dap.continue, { desc = "Start/continue debugging" })
    keymap("n", "<F10>", dap.step_over, { desc = "Step over" })
    keymap("n", "<F11>", dap.step_into, { desc = "Step into" })
    keymap("n", "<F12>", dap.step_out, { desc = "Step out" })
    keymap("n", "<leader>b", dap.toggle_breakpoint, { desc = "Toggle breakpoint" })
    keymap("n", "<leader>dO", dap.step_over, { desc = "Step over (alt)" })
    keymap("n", "<leader>dC", dap.run_to_cursor, { desc = "Run to cursor" })
    keymap("n", "<leader>dr", dap.repl.toggle, { desc = "Toggle DAP REPL" })
    keymap("n", "<leader>dj", dap.down, { desc = "Go down stack frame" })
    keymap("n", "<leader>dk", dap.up, { desc = "Go up stack frame" })

    -- .NET specific setup using easy-dotnet.nvim
    local dotnet = require("easy-dotnet")
    require("easy-dotnet.netcoredbg").register_dap_variables_viewer()

    local debug_dll = nil
    local function ensure_dll()
      if debug_dll then return debug_dll end
      local dll = dotnet.get_debug_dll(true)
      debug_dll = dll
      return dll
    end

    for _, ft in ipairs({ "cs", "fsharp" }) do
      dap.configurations[ft] = {
        {
          type = "coreclr",
          name = "Program",
          request = "launch",
          env = function()
            local dll = ensure_dll()
            return dotnet.get_environment_variables(dll.project_name, dll.relative_project_path) or nil
          end,
          program = function()
            local dll = ensure_dll()
            local co = coroutine.running()
            rebuild_project(co, dll.project_path)
            return dll.relative_dll_path
          end,
          cwd = function()
            local dll = ensure_dll()
            return dll.relative_project_path
          end,
        },
        {
          type = "coreclr",
          name = "Test",
          request = "attach",
          processId = function()
            local res = dotnet.experimental.start_debugging_test_project()
            return res.process_id
          end,
        },
      }
    end

    -- Reset debug_dll after each session
    dap.listeners.before["event_terminated"]["easy-dotnet"] = function()
      debug_dll = nil
    end

    dap.adapters.coreclr = {
      type = "executable",
      command = "netcoredbg", -- make sure this is in PATH
      args = { "--interpreter=vscode" },
    }
  end,
})

require('mason').setup({
  registries = {
    'github:Crashdummyy/mason-registry',
    'github:mason-org/mason-registry',
  },
})

-- Setup Trouble
require("trouble").setup({
  position = "bottom",            -- Position of the list: "bottom", "top", "left", or "right"
  height = 12,                   -- Height of the list when position is top or bottom
  width = 50,                    -- Width of the list when position is left or right
  mode = "workspace_diagnostics",-- "workspace_diagnostics", "document_diagnostics", "quickfix", "lsp_references", "loclist"
  fold_open = "",               -- Icon for open folds
  fold_closed = "",             -- Icon for closed folds
  auto_open = false,             -- Automatically open the list when diagnostics appear
  auto_close = true,             -- Automatically close the list when there are no diagnostics
  use_lsp_diagnostic_signs = true, -- Use LSP diagnostic signs
})


-- Roslyn LSP setup
require("roslyn").setup({
  dotnet_cmd = "dotnet", -- ensure dotnet SDK is installed
  lsp = {
    on_attach = function(client, bufnr)
      -- Default on_attach
      require("lvim.lsp").common_on_attach(client, bufnr)

      -- Keymaps (like VS)
      local opts = { buffer = bufnr }
      vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
      vim.keymap.set("n", "gr", vim.lsp.buf.references, opts)
      vim.keymap.set("n", "K", vim.lsp.buf.hover, opts)
      vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
    end,
    capabilities = vim.lsp.protocol.make_client_capabilities(),
  }
})

-- Signature help
require("lsp_signature").setup {
  floating_window = true,
  hint_enable = true,
  handler_opts = { border = "rounded" },
}

-- LSPSaga (tooltips, finder, code actions)
require("lspsaga").setup {
  symbol_in_winbar = { enable = true },
  ui = { border = "rounded" },
}

-- Progress indicator
require("fidget").setup {}

-- Formatter (csharpier)
local formatters = require "lvim.lsp.null-ls.formatters"
formatters.setup {
  { command = "csharpier", filetypes = { "cs" } },
}

-- Debugger config


-- DOTNET CONFIG

local dap = require("dap")
dap.adapters.coreclr = {
  type = 'executable',
  command = 'netcoredbg',
  args = { '--interpreter=vscode' }
}

dap.configurations.cs = {
  {
    type = "coreclr",
    name = "Launch - .NET Core",
    request = "launch",
    program = function()
      local dll = require("easy-dotnet").get_debug_dll(true)
      rebuild_project(dll.project_path)      -- build first
      return dll.relative_dll_path           -- must return string
    end,
    cwd = function()
      local dll = require("easy-dotnet").get_debug_dll(true)
      return dll.relative_project_path
    end,
    env = function()
    local dll = require("easy-dotnet").get_debug_dll(true)
      local env_vars = require("easy-dotnet").get_environment_variables(dll.project_name, dll.relative_project_path) or {}
      env_vars.ASPNETCORE_ENVIRONMENT = "Development"
      return env_vars    end,
  },
}

-- DAP UI (debug panels)
require("dapui").setup()

