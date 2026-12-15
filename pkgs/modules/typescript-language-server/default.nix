{ nodepkgs }:
{ pkgs, lib, ... }:
let
  inherit (nodepkgs) typescript-language-server;
  typescript = nodepkgs.typescript_5 or nodepkgs.typescript;
in
{
  id = lib.mkDefault "typescript-language-server";
  name = lib.mkDefault "TypeScript Language Server";
  displayVersion = lib.mkDefault (lib.versions.majorMinor typescript-language-server.version);
  description = lib.mkDefault ''
    TypeScript (& JavaScript) language server.
  '';
  replit.dev.languageServers.typescript-language-server = {
    name = "TypeScript Language Server";
    displayVersion = typescript-language-server.version;
    language = "javascript";
    start = "${typescript-language-server}/bin/typescript-language-server --stdio";

    initializationOptions = {
      disableAutomaticTypingAcquisition = true;
      maxTsServerMemory = 1536;
      tsserver.fallbackPath = "${typescript}/lib/node_modules/typescript/lib";
    };

    extensions = [ ".js" ".jsx" ".ts" ".tsx" ".mjs" ".mts" ".cjs" ".cts" ".es6" ".json" ];
  };
}
