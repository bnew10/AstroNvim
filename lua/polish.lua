-- This will run last in the setup process.
-- This is just pure lua so anything that doesn't
-- fit in the normal config locations above can go here

_G.popts = function(...) return require("astrocore").plugin_opts(...) end

_G.inspect = function(...) require("snacks").debug.inspect(...) end
_G.log = function(...) require("snacks").debug.log(...) end

-- On a Linux box inside Rex, open links and files on the computer that runs the Rex app (gx, :Open, neo-tree's O).
if vim.env.REX_BLOCK and vim.fn.has "linux" == 1 then
  local open = vim.ui.open
  vim.ui.open = function(path, opt)
    -- vim.ui.open appends the path to opt.cmd in place, so build the table per call
    return open(path, vim.tbl_extend("keep", opt or {}, { cmd = { "rex", "open" } }))
  end
end
