{ pkgs, nodejs }:
let
  typescript = pkgs.typescript_5.override {
    buildNpmPackage = pkgs.buildNpmPackage.override { inherit nodejs; };
  };
in
{
  inherit (pkgs) pnpm;
  yarn = pkgs.yarn.override { inherit nodejs; };
  prettier = pkgs.prettier.override { inherit nodejs; };
  inherit typescript;
  typescript-language-server = pkgs.typescript-language-server.override {
    inherit nodejs;
    typescript_5 = typescript;
  };
}
