# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

This is an AstroNvim v6 user configuration. It is used across a mixed fleet — arm64 and x86_64 macOS plus Debian-family Linux — so nothing here may hardcode an Apple Silicon path; probe instead (see JDTLS below). It uses lazy.nvim for plugin management with `<Space>` as leader and `,` as localleader.

## Linting and Formatting

- **Lua linting:** `selene` (configured in `selene.toml`, std = neovim)
- **Lua formatting:** `stylua` (via conform.nvim). Run `:ConformInfo` to check formatter status
- Format-on-save is enabled globally except for java, javascript, xml, and css filetypes
- CLI checks (before committing): `selene lua/ tests/` (lint), `stylua --check lua/ tests/` (format check)

## Architecture

### Boot sequence

`init.lua` → `lua/lazy_setup.lua` (lazy.nvim setup) → `lua/community.lua` (AstroCommunity packs) → `lua/plugins/` (user plugins) → `lua/polish.lua` (final runtime setup)

### Plugin spec conventions

- Each file in `lua/plugins/` returns a `LazySpec` table for a single plugin or plugin group
- Keymaps are defined inside plugin specs via `astrocore` `opts.mappings` — not in a central keymaps file. To find a mapping, grep for the key sequence across `lua/plugins/`
- Some plugins use a `specs` key to co-configure other plugins (e.g., snacks.lua adds mappings via an astrocore spec)

### Key directories

- `lua/plugins/config/` — extracted config modules (currently `jdtls_config.lua` for Java LSP)
- `lua/mason_overrides/` — a `lua:` Mason registry that `lua/plugins/mason.lua` puts *in front of* mason-org/mason-registry (AstroNvim's opts function has already appended the GitHub one, so a plain `registries` table would land behind it and lose). One module per package whose upstream recipe is broken; each pins its package, so delete an entry once upstream is fixed
- `lua/lsp/` — native `vim.lsp.Config` tables loaded by Neovim's built-in LSP framework (not lspconfig). Files here are named after the LSP server
- `ftplugin/` — filetype-specific settings (e.g., `sql.lua` sets `formatprg`)
- `tests/` — standalone `nvim -l tests/<name>.lua` scripts (no framework). `jdtls_probes_test.lua` `load()`s the real helper chunk out of `jdtls_config.lua` rather than copying it, so it cannot drift from the code it tests. `rex_open_test.lua` loads the real `lua/polish.lua` and checks its `$BROWSER` wrap of `vim.ui.open` the same way, with `BROWSER` stubbed and fake `rex`/`rex-open` first on PATH.

### JDTLS (Java)

Java LSP is handled entirely by nvim-jdtls, not mason-lspconfig. The active config is `lua/plugins/config/jdtls_config.lua` which uses a `~/.local/bin/jdtls` wrapper script for the cmd (absolute path, because Mason prepends its own `bin/` to PATH inside Neovim). `ftplugin/off-java.lua` is an older inline version (not loaded). JDTLS formatting is disabled; jdtls is excluded from mason-lspconfig's automatic_enable.

Mason's jdtls comes from `lua/mason_overrides/jdtls.lua`, not upstream. Upstream's recipe downloads a `download.eclipse.org/jdtls/snapshots/` tarball with a hardcoded build stamp, and Eclipse prunes old snapshots, so `:MasonInstall jdtls` failed with `wget failed with exit code 8`, which was a 404. The override fetches the same version from `milestones/<version>/`, which is never pruned. It pins jdtls at v1.64.0, so remove it once mason-org/mason-registry#18482 (or an equivalent fix) merges.

`settings.java.configuration.runtimes` is **probed at FileType-java time, never hardcoded** — the same config runs on arm64/x86_64 macOS and on Linux, and brew's `openjdk@8` pins `depends_on arch: :x86_64` on macOS, so on Apple Silicon it *errors* rather than merely lacking a bottle (Java 8 comes from the `zulu@8` cask, a manual step outside converge because its `.pkg` needs sudo). Each entry is included only if found:

- **JavaSE-1.8** (`default = true` when present): `vim.env.JAVA_HOME` first — exported by `~/.java_env`, which the managed `~/.zshrc` sources — but only after confirming it is really a JDK 8, since it is user env that may point at any version and a wrong *default* runtime silently type-checks Java 8 code against newer semantics. Then macOS `/usr/libexec/java_home -v 1.8.0` and a scan of `/Library/Java/JavaVirtualMachines/*/Contents/Home`, else Linux linuxbrew `openjdk@8/libexec` and `/usr/lib/jvm/java-8-openjdk-*`. On macOS a candidate must pass **both** tests — executable `bin/javac` *and* a `release` file saying `JAVA_VERSION="1.8` — because `java_home` lies in two directions: it **never fails** (an unmatched `-v` prints the newest JDK and exits 0, so its return code is dead weight and `-v 1.8` would hand back JDK 21 on a box with no Java 8 — hence `-v 1.8.0`, the prefix every real JDK 8 uses), and it ranks the browser applet-plugin JRE (`1.8.441.07`) above a real JDK 8 (`1.8.0_441`) while that JRE ships a `release` claiming 1.8 and no compiler. The `/Library/Java` scan is what still finds the real Oracle/Zulu install when the applet plugin outranks it and `JAVA_HOME` is unset (GUI Neovim, launched without a login shell). Linux needs neither test, its candidate paths are version-pinned already. Nothing found → a `vim.notify` WARN, because the fallback (jdt.ls's own 21+ JDK) is otherwise invisible.
- Both finders are **memoized module-locally** (`resolve_jdks`): the module body runs per `FileType java` buffer, so an unmemoized probe would fork `java_home` for every Java file opened and re-fire the WARN each time. The WARN therefore lands at most once per session. `tests/jdtls_probes_test.lua` covers all of this.
- **JavaSE-21**: keg-only `openjdk@21` under `$HOMEBREW_PREFIX`, `/opt/homebrew`, `/usr/local`, `/home/linuxbrew/.linuxbrew` — macOS layout (`libexec/openjdk.jdk/Contents/Home`) then Linux (`libexec`). `HOMEBREW_PREFIX` is only exported by interactive shells, so it is absent for GUI/agent-spawned Neovim and must be treated as optional.

### smart-splits and Rex

`lua/plugins/smart-splits.lua` runs smart-splits **v3** from `smart-splits-nvim/smart-splits.nvim`. AstroNvim ships its own spec for this plugin under the old `mrjones2014/` name and pins it to `^2` in its lazy snapshot. The user spec has the same plugin name and loads last, so its URL and `version = "^3.0.0"` win. v3 has no built-in multiplexer adapters. Each one is a separate plugin named in `mux.backend`.

- **Backend:** `bnew10/backend-rex`, module `smart-splits-backend-rex`. At Neovim's edge, `<C-hjkl>` focus the neighbouring Rex pane and `<M-hjkl>` resize it, with one `rex do` process per keypress.
- **`dev` is computed, never hardcoded.** `lazy_setup.lua` sets `dev.fallback = false`, so a plain `dev = true` breaks every machine without a checkout at `~/repos/backend-rex`. Those machines must clone the backend from GitHub.
- **`mux.warn_if_unusable = false`.** Core warns at setup when a backend is configured but none detects, and this config also runs outside Rex.
- **`move.at_edge = "stop"`.** No wrap at a Rex edge, to match the Rex pane keys. It also stops wrapping among Neovim's own windows.
- **`<C-\>` runs `wincmd p`.** v3 removed `move_cursor_previous`.
- **The Rex half lives in machine-config**, not here. Rex has to pass `ctrl` and `alt` + `hjkl` through to Neovim, and those bindings are in `dotfiles/dot_config/rex/keys.lua` there. `:checkhealth smart-splits` makes one real round trip to Rex and reports why it failed.

### Opening links through Rex

`lua/polish.lua` wraps `vim.ui.open` so that `gx`, `:Open`, neo-tree's `O`, and snacks gitbrowse run `$BROWSER`. Neovim's `vim.ui.open` never reads `BROWSER` on its own. The wrap installs when `$BROWSER` is set and holds a word, and its `cmd` is `$BROWSER` split on whitespace. A colon-separated list or a `%s` placeholder is not parsed (the `ponytail:` comment there).

- **Rex sets `BROWSER`, so Rex decides where the wrap applies.** Since Rex Server & CLI preview.27, a new terminal on a Linux Rex server gets `BROWSER=rex-open` unless `BROWSER` is already set. `rex-open` is `rex open` under another name: it opens the link on the computer that runs the Rex app, and the Linux box itself has no desktop and no `xdg-open`. macOS servers do not set it, so macOS keeps its own `open`. `REX_BROWSER=off` in the server's environment turns it off. machine-config does not export `BROWSER`.
- **Older terminals have no Rex-set `BROWSER`.** A terminal on a server older than preview.27, or opened before the server restarted onto it, has none, and the wrap stays off in a Neovim started there. A `BROWSER='rex open'` such a pane still carries works too.
- **The `cmd` table is built per call.** `vim.ui.open` appends the path to `opt.cmd` in place, so a shared table grows by one argument per call.
- **Files go through `rex-open` too.** It copies the file to the Rex app's computer and opens it there. `gx` kills its opener after 1 second, so a large copy can fail with `command timeout (124)`.
- **A caller's own `opt.cmd` wins.** `tests/rex_open_test.lua` checks the condition, the arguments, and the caller's override.

### Picker

Snacks.nvim is the picker (not Telescope). LSP navigation (references, definitions, implementations, declarations) uses `snacks.picker.lsp_*` with ivy layout. File/grep pickers include `--hidden` and `--no-ignore-vcs` flags by default.

### Local plugin development

`lazy.nvim` dev path is `~/repos` — plugins with `dev = true` are loaded from there.

### Notable custom modules

- `lua/strike.lua` — visual selection strikethrough toggle (currently disabled in init.lua, mapped to `gs` in visual mode in astrocore)
- `lua/polish.lua` — sets up global helpers: `_G.inspect()` and `_G.log()` (both delegate to snacks.debug), `_G.popts()` for reading plugin opts, and wraps `vim.ui.open` to run `$BROWSER` when it is set (see Opening links through Rex)
