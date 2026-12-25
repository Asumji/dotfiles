vim.opt.tabstop = 4      -- a tab character is displayed 4 columns wide
vim.opt.shiftwidth = 4   -- indenting with >> or automatic indent uses 4 columns
vim.opt.softtabstop = 4  -- the Tab key moves 4 columns
vim.opt.expandtab = true -- insert spaces instead of tab characters (false = real tabs)

-- See-through background, with a trace of grey so you can tell Neovim is open: the main
-- background groups get #060608, a color that kitty.conf (transparent_background_colors) draws
-- at 0.8 opacity; the rest of the terminal keeps kitty's normal 0.6.
local SEE_THROUGH = "#060608"
local GROUPS = {
    "Normal", "NormalNC", "NormalFloat", "FloatBorder", "SignColumn", "EndOfBuffer",
    "LineNr", "CursorLineNr", "FoldColumn",
}
local function see_through()
    for _, group in ipairs(GROUPS) do
        local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
        hl.bg = SEE_THROUGH
        vim.api.nvim_set_hl(0, group, hl)
    end
end
see_through()
-- again whenever a colorscheme is loaded (it would set its own backgrounds)
vim.api.nvim_create_autocmd("ColorScheme", { callback = see_through })
