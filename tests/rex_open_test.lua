-- Run: nvim -l tests/rex_open_test.lua   (prints PASS/FAIL, exits non-zero on failure)
--
-- Loads the REAL lua/polish.lua and checks its vim.ui.open wrap for Rex. Stubs, not
-- this machine: REX_BLOCK, vim.fn.has, and a fake `rex` first on PATH that logs its
-- argv, so the same file passes on arm64/x86_64 macOS and Linux, inside Rex or not.
local POLISH = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h") .. "/lua/polish.lua"

local fails = 0
local function check(label, got, want)
  local ok = got == want
  if not ok then fails = fails + 1 end
  print(string.format("%-48s %s", label, ok and "PASS" or "FAIL"))
  if not ok then print("  got : " .. tostring(got) .. "\n  want: " .. tostring(want)) end
end

-- Fake executables: each logs its own name and every argument bracketed, one line per run.
local bin = vim.fn.tempname()
local log = bin .. "/argv.log"
vim.fn.mkdir(bin, "p")
for _, name in ipairs { "rex", "mine" } do
  vim.fn.writefile({
    "#!/bin/sh",
    'line="${0##*/}"',
    'for a in "$@"; do line="$line [$a]"; done',
    "printf '%s\\n' \"$line\" >> " .. vim.fn.shellescape(log),
  }, bin .. "/" .. name)
  vim.uv.fs_chmod(bin .. "/" .. name, tonumber("755", 8))
end
vim.env.PATH = bin .. ":" .. vim.env.PATH

-- Run vim.ui.open, wait for the process, return what the fakes logged.
local function opened(url, opt)
  vim.fn.writefile({}, log)
  local obj, err = vim.ui.open(url, opt)
  if not obj then return "error: " .. tostring(err) end
  obj:wait(5000)
  return table.concat(vim.fn.readfile(log), "\n")
end

-- Load polish.lua on a stubbed box, then put the real environment back.
local stock_open, real_has, real_block = vim.ui.open, vim.fn.has, vim.env.REX_BLOCK
local function load_polish(rex_block, os_name)
  vim.ui.open = stock_open
  vim.env.REX_BLOCK = rex_block
  vim.fn.has = function(f)
    if f == "mac" or f == "linux" then return f == os_name and 1 or 0 end
    return real_has(f)
  end
  dofile(POLISH)
  vim.fn.has = real_has
  vim.env.REX_BLOCK = real_block
end

load_polish("1", "linux")
check(
  "linux+rex: first open runs rex open <url>",
  opened "https://example.com/a?b=1#c",
  "rex [open] [https://example.com/a?b=1#c]"
)
check(
  "linux+rex: second open runs rex open <url>",
  opened "https://example.org/second",
  "rex [open] [https://example.org/second]"
)
check(
  "linux+rex: caller's own opt.cmd wins",
  opened("https://example.net/", { cmd = { "mine" } }),
  "mine [https://example.net/]"
)

load_polish(nil, "linux")
check("linux, no REX_BLOCK: vim.ui.open untouched", vim.ui.open == stock_open, true)

load_polish("1", "mac")
check("mac+rex: vim.ui.open untouched", vim.ui.open == stock_open, true)

vim.ui.open = stock_open
vim.fn.delete(bin, "rf")
print(fails == 0 and "\nALL REX OPEN CHECKS PASS" or ("\n" .. fails .. " REX OPEN CHECKS FAILED"))
os.exit(fails == 0 and 0 or 1)
