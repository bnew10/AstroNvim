-- This will run last in the setup process.
-- This is just pure lua so anything that doesn't
-- fit in the normal config locations above can go here

_G.popts = function(...) return require("astrocore").plugin_opts(...) end

_G.inspect = function(...) require("snacks").debug.inspect(...) end
_G.log = function(...) require("snacks").debug.log(...) end

-- Neovim's vim.ui.open (gx, :Open, neo-tree's O, snacks gitbrowse) never reads $BROWSER, so route it through
-- $BROWSER when that is set. A Rex terminal on a Linux server sets BROWSER=rex-open, which opens links and files
-- on the computer that runs the Rex app (the box itself has no desktop and no xdg-open).
-- ponytail: whitespace split only, no colon-separated list and no %s placeholder; parse those if a BROWSER needs them.
local browser = vim.split(vim.env.BROWSER or "", "%s+", { trimempty = true })
if #browser > 0 then
  local open = vim.ui.open
  vim.ui.open = function(path, opt)
    -- vim.ui.open appends the path to opt.cmd in place, so hand it a fresh copy per call
    return open(path, vim.tbl_extend("keep", opt or {}, { cmd = vim.list_slice(browser) }))
  end
end
