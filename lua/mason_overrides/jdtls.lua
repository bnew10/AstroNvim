-- Upstream's jdtls recipe (mason-registry packages/jdtls/package.yaml) downloads
-- from download.eclipse.org/jdtls/snapshots/ with a hardcoded build stamp, and
-- Eclipse prunes old snapshots: v1.64.0's `-202610191322` tarball now 404s, so
-- `:MasonInstall jdtls` fails with "wget failed with exit code 8".
-- milestones/<version>/ holds the release build and is never pruned.
--
-- This pins jdtls to v1.64.0. Delete this file and its entry in init.lua once
-- upstream stops using snapshot URLs (mason-org/mason-registry#18482), or
-- jdtls will never update past this version.
local version = "1.64.0"
local build = "202612071418"
local url = ("https://download.eclipse.org/jdtls/milestones/%s/jdt-language-server-%s-%s.tar.gz"):format(
  version,
  version,
  build
)
local lombok = "https://projectlombok.org/downloads/lombok.jar"

return {
  name = "jdtls",
  description = "Java language server.",
  homepage = "https://github.com/eclipse/eclipse.jdt.ls",
  licenses = { "EPL-2.0" },
  languages = { "Java" },
  categories = { "LSP" },
  source = {
    id = "pkg:generic/eclipse/eclipse.jdt.ls@v" .. version,
    download = {
      {
        target = { "darwin_x64", "darwin_arm64" },
        files = { ["jdtls.tar.gz"] = url, ["lombok.jar"] = lombok },
        config = "config_mac/",
      },
      {
        target = "linux",
        files = { ["jdtls.tar.gz"] = url, ["lombok.jar"] = lombok },
        config = "config_linux/",
      },
      {
        target = "win",
        files = { ["jdtls.tar.gz"] = url, ["lombok.jar"] = lombok },
        config = "config_win/",
      },
    },
  },
  schemas = {
    lsp = "vscode:https://raw.githubusercontent.com/redhat-developer/vscode-java/master/package.json",
  },
  bin = { jdtls = "python:bin/jdtls" },
  share = {
    ["jdtls/lombok.jar"] = "lombok.jar",
    ["jdtls/plugins/"] = "plugins/",
    ["jdtls/plugins/org.eclipse.equinox.launcher.jar"] = "plugins/org.eclipse.equinox.launcher_1.8.0.v20260804-1928.jar",
    ["jdtls/config/"] = "{{source.download.config}}",
  },
  neovim = { lspconfig = "jdtls" },
}
