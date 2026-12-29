-- Complete the original optional Mason and parser bootstrap. Fail on missing tools.
local function install()
  require("lazy").load({ plugins = { "mason.nvim" } })
  local packages = {
    ["lua-language-server"] = "lua-language-server@3.19.4",
    taplo = "taplo@0.10.0",
    marksman = "marksman@2026-12-18",
    codelldb = "codelldb@v1.12.3",
  }
  local function missing()
    local names = {}
    for command, package in pairs(packages) do
      if vim.fn.executable(command) ~= 1 then table.insert(names, package) end
    end
    return names
  end
  local names = missing()
  if #names > 0 then
    vim.cmd("MasonInstall " .. table.concat(names, " "))
    assert(vim.wait(180000, function() return #missing() == 0 end, 250),
      "Mason tools missing: " .. table.concat(missing(), ", "))
  end
  local ts = require("nvim-treesitter")
  local parsers = LazyVim.opts("nvim-treesitter").ensure_installed
  ts.install(parsers, { max_jobs = 4 }):wait(180000)
  local installed = ts.get_installed("parsers")
  for _, parser in ipairs(parsers) do
    assert(vim.tbl_contains(installed, parser), "Missing parser: " .. parser)
  end
  print("Verified " .. #installed .. " parsers")
end
local ok, err = pcall(install)
if not ok then
  print(err)
  vim.cmd("cquit 1")
end
