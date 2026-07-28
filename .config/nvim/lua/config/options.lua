vim.g.lazyvim_picker = "fzf"

local mason_bin = vim.fn.stdpath "data" .. "/mason/bin"
local path = vim.env.PATH or ""
if not vim.list_contains(vim.split(path, ":", { plain = true }), mason_bin) then
  vim.env.PATH = mason_bin .. ":" .. path
end

vim.opt.completeopt = { "menuone", "noselect", "noinsert" }
vim.opt.shortmess = vim.opt.shortmess + { c = true }
vim.opt.updatetime = 300
vim.opt.signcolumn = "yes"
vim.opt.relativenumber = false
vim.opt.number = true
vim.opt.spell = false
vim.opt.wrap = false

vim.diagnostic.config {
  virtual_text = true,
  underline = true,
}
