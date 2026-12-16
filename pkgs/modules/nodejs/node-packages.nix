{ pkgs, nodejs }:
let
  typescript = pkgs.typescript_5.override {
    buildNpmPackage = pkgs.buildNpmPackage.override { inherit nodejs; };
  };
in
{
  pnpm = pkgs.pnpm_10;
  yarn = pkgs.yarn.override { inherit nodejs; };
  prettier = pkgs.prettier.override { inherit nodejs; };
  inherit typescript;
  typescript-language-server = pkgs.typescript-language-server.override {
    inherit nodejs;
    typescript_5 = typescript;
  };
}
