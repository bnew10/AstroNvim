-- A Lua Mason registry, listed ahead of mason-org/mason-registry, for packages
-- whose upstream recipe is broken. Each entry maps a package name to the module
-- that returns its spec, in the same shape as the upstream package.yaml.
-- Remove an entry once upstream ships a working recipe, or it stays pinned.
return {
  jdtls = "mason_overrides.jdtls",
}
