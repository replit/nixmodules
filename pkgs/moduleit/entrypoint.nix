{ pkgs ? import <nixpkgs-unstable> { }
, configPath
, deployment ? false
}:
let
  module = (pkgs.lib.evalModules {
    modules = [
      configPath
      (import ./module-definition.nix)
    ];
    specialArgs = {
      inherit pkgs;
      pkgs-unstable = pkgs;
      modulesPath = builtins.toString ./.;
    };
  });
  result =
    if deployment then module.config.replit.buildDeploymentModule
    else module.config.replit.buildModule;
in
pkgs.lib.lazyDerivation {
  derivation = result;
  passthru = {
    moduleId = module.config.id;
  } // pkgs.lib.optionalAttrs (!deployment) {
    shellPackage = pkgs.callPackage ./shell-package.nix {
      name = "replit-shell-${module.config.id}";
      moduleId = module.config.id;
      module = result;
      packages = module.config.replit.packages ++ module.config.replit.dev.packages;
      env = result.moduleConfig.env;
    };
  };
}
