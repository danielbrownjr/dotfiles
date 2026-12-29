-- Forge adds OSC 52 copy to LazyVim/starter.
-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here
vim.keymap.set("v", "<leader>Y", function()
  local lines = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = vim.fn.mode() })
  require("vim.ui.clipboard.osc52").copy("+")(lines)
end, { desc = "Copy via OSC 52" })
vim.keymap.set("i", "jk", "<esc>", { desc = "Exit insert mode" })
vim.keymap.set("i", "kj", "<esc>", { desc = "Exit insert mode" })

vim.opt.timeoutlen = 300
