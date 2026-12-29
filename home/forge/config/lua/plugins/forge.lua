local servers = {}
for name in ("pyright ruff rust_analyzer clangd ts_ls gopls bashls marksman jsonls yamlls taplo dockerls"):gmatch("%S+") do
  servers[name] = { mason = false }
end
servers.ruff.on_attach = function(client)
  client.server_capabilities.hoverProvider = false
end
local formats = {
  python = { "ruff_format" },
  c = { "clang_format" },
  cpp = { "clang_format" },
  go = { "gofmt" },
  rust = { "rustfmt" },
  sh = { "shfmt" },
}
for name in ("javascript javascriptreact typescript typescriptreact markdown json jsonc yaml"):gmatch("%S+") do
  formats[name] = { "prettier" }
end
return {
  { "jay-babu/mason-nvim-dap.nvim", opts = { automatic_installation = false } },
  { "LazyVim/LazyVim", opts = { colorscheme = "tokyonight-night" } },
  {
    "folke/tokyonight.nvim",
    opts = {
      on_colors = function(c)
        c.bg = "#161c20"
        c.blue = "#51cbd1"
        c.green = "#51d6a4"
      end,
    },
  },
  { "neovim/nvim-lspconfig", opts = { servers = servers } },
  { "stevearc/conform.nvim", opts = { formatters_by_ft = formats } },
  { "nvim-treesitter/nvim-treesitter", opts = { ensure_installed = {
    "cpp",
    "rust",
    "go",
    "gomod",
    "tsx",
    "toml",
    "dockerfile",
  } } },
  {
    "folke/sidekick.nvim",
    opts = { nes = { enabled = false } },
    keys = {
      {
        "<leader>ac",
        function()
          require("sidekick.cli").toggle({ name = "codex", focus = true })
        end,
        desc = "Codex CLI",
      },
      {
        "<leader>aa",
        function()
          require("sidekick.cli").select()
        end,
        desc = "Select agent",
      },
    },
  },
  {
    "mfussenegger/nvim-dap",
    opts = function()
      local d = require("dap")
      d.adapters.python =
        { type = "executable", command = vim.env.F .. "/py/bin/python", args = { "-m", "debugpy.adapter" } }
      d.configurations.python = {
        {
          type = "python",
          request = "launch",
          name = "Current file",
          program = "${file}",
          pythonPath = function()
            return vim.fn.exepath("python3")
          end,
        },
      }
      d.adapters.codelldb =
        { type = "server", port = "${port}", executable = { command = "codelldb", args = { "--port", "${port}" } } }
      for _, ft in ipairs({ "c", "cpp", "rust" }) do
        d.configurations[ft] = {
          {
            type = "codelldb",
            request = "launch",
            name = "Launch binary",
            program = function()
              return vim.fn.input("Executable: ", vim.fn.getcwd() .. "/", "file")
            end,
          },
        }
      end
      d.adapters.delve = {
        type = "server",
        port = "${port}",
        executable = { command = "dlv", args = { "dap", "-l", "127.0.0.1:${port}" } },
      }
      d.configurations.go = { { type = "delve", request = "launch", name = "Package", program = "${fileDirname}" } }
    end,
  },
}
