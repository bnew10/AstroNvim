---@type LazySpec
return {
  "mason-org/mason.nvim",
  opts = function(_, opts)
    -- Mason takes a package from the first registry that has it, and AstroNvim's
    -- own opts function has already appended mason-org/mason-registry by now, so
    -- the overrides must go in front rather than through a plain `registries` table.
    opts.registries = opts.registries or {}
    table.insert(opts.registries, 1, "lua:mason_overrides")
  end,
}
