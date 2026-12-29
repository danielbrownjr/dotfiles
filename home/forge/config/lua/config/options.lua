-- Forge adds diagnostic settings and an optional local override to LazyVim/starter.
-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
vim.opt.timeoutlen = 550
vim.diagnostic.config({ severity_sort = true, virtual_text = { spacing = 2 }, float = { border = "rounded" } })
local host = vim.fn.stdpath("config") .. "/host.lua"
if vim.fn.filereadable(host) == 1 then
  dofile(host)
end
