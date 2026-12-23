{
  description = "Nix expressions for defining Replit development environments";
  inputs.nixpkgs-24_11.url = "github:nixos/nixpkgs/nixos-24.11";
  inputs.nixpkgs-25_11.url = "github:nixos/nixpkgs/nixos-25.11";
  inputs.nixpkgs-master.url = "github:nixos/nixpkgs/master";
  inputs.nixpkgs-staging.url = "github:nixos/nixpkgs/staging-next";
  inputs.nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
  inputs.nixpkgs-nodejs.url = "github:nixos/nixpkgs/5873d3da531a3a8320c9e639e2147eccbe7f2d0d";
  inputs.nixpkgs-php.url = "github:nixos/nixpkgs/3a1518b83f363bc3d1178c0b784425f5269189d5";
  inputs.nixpkgs-docker.url = "github:nixos/nixpkgs/fcb54ddcc974cff59bdfb7c1ac9e080299763d2d";
  inputs.nixpkgs-zig.url = "github:nixos/nixpkgs/ecb441f22067ba1d6312f4932a7c64efa8d19a7b";
  inputs.zig-overlay.url = "github:mitchellh/zig-overlay/ee376d4012e3c853123ca7083af852313235407c";
  inputs.zig-overlay.inputs.nixpkgs.follows = "nixpkgs-zig";
  inputs.fenix.url = "github:nix-community/fenix";
  inputs.fenix.inputs.nixpkgs.follows = "nixpkgs";
  inputs.prybar.url = "github:replit/prybar";
  inputs.prybar.inputs.nixpkgs.follows = "nixpkgs";
  inputs.ztoc-rs.url = "github:replit/ztoc-rs";
  inputs.ztoc-rs.inputs.nixpkgs.follows = "nixpkgs";
  inputs.replit-rtld-loader.url = "github:replit/replit_rtld_loader";
  inputs.replit-rtld-loader.inputs.nixpkgs.follows = "nixpkgs";

  outputs = { self, nixpkgs, nixpkgs-24_11, nixpkgs-25_11, nixpkgs-master, nixpkgs-staging, nixpkgs-nodejs, nixpkgs-php, nixpkgs-docker, nixpkgs-zig, zig-overlay, prybar, fenix, replit-rtld-loader, ... }:
    let
      mkPkgs = nixpkgs-spec: system: import nixpkgs-spec {
        inherit system;
        overlays = [
          self.overlays.default
          prybar.overlays.default
          fenix.overlays.default
          (final: _: {
            replit-rtld-loader = final.stdenv.mkDerivation {
              pname = "replit_rtld_loader";
              version = "1";
              src = replit-rtld-loader;
              # Even with -nostdlib, GCC can emit a memset for large zero initializers.
              # Inline string operations and reject unresolved symbols at link time.
              env.NIX_CFLAGS_COMPILE = "-ffreestanding -minline-all-stringops";
              env.NIX_LDFLAGS = "-z defs";
              installPhase = ''
                mkdir $out
                mv rtld_loader.so $out/
              '';
              doInstallCheck = true;
              installCheckPhase = ''
                # glibc can ignore a broken audit module and still exit successfully.
                # Require a library reachable only through the loader's fallback path.
                $CC -shared -fPIC -x c /dev/null -o libaudit-probe.so
                $CC -x c -o probe - <<'EOF'
                #include <dlfcn.h>
                int main(void) {
                  return !dlopen("libaudit-probe.so", RTLD_NOW);
                }
                EOF
                if ./probe; then
                  echo "Found libaudit-probe.so without the audit module" >&2
                  exit 1
                fi
                if ! LD_AUDIT="$out/rtld_loader.so" \
                     GLIBC_TUNABLES=glibc.rtld.optional_static_tls=10000 \
                     REPLIT_LD_LIBRARY_PATH="$PWD" ./probe 2>stderr || test -s stderr; then
                  cat stderr >&2
                  echo "Failed to load libaudit-probe.so cleanly" >&2
                  exit 1
                fi
              '';
            };
          })
        ];
        # replbox and databricks-cli have unfree licenses
        config.allowUnfreePredicate = pkg: builtins.elem (nixpkgs.lib.getName pkg) [
          "replbox"
          "databricks-cli"
        ];
      };

      pkgs-24_11 = mkPkgs nixpkgs-24_11 "x86_64-linux";
      pkgs-25_11 = import nixpkgs-25_11 { system = "x86_64-linux"; };
      # TODO: once nodejs update lands in unstable, switch to that
      pkgs-master = mkPkgs nixpkgs-master "x86_64-linux";
      pkgs-staging = mkPkgs nixpkgs-staging "x86_64-linux";
      pkgs-php = import nixpkgs-php { system = "x86_64-linux"; };
      pkgs-nodejs = import nixpkgs-nodejs { system = "x86_64-linux"; };
      # Keep the shipped toolchains pinned while moving their module definitions in-tree.
      pkgs-docker = import
        (nixpkgs-docker.legacyPackages.x86_64-linux.applyPatches {
          name = "nixpkgs-unstable-patched";
          src = nixpkgs-docker;
          patches = [ ];
        })
        { system = "x86_64-linux"; };
      pkgs-zig = import nixpkgs-zig {
        system = "x86_64-linux";
        overlays = [ zig-overlay.overlays.default ];
      };
      # Shared library security updates from the December 2026 Node.js security releases.
      openssl-patched = pkgs-nodejs.openssl.overrideAttrs (_: {
        version = "3.5.10";
        src = pkgs-nodejs.fetchurl {
          url = "https://github.com/openssl/openssl/releases/download/openssl-3.5.10/openssl-3.5.10.tar.gz";
          hash = "sha256-gJxzAi372l3HxsaQjLg41Zy7rOYcAvTmtcvws8RWygM=";
        };
      });
      llhttp-patched = pkgs-nodejs.llhttp.overrideAttrs (_: {
        version = "9.5.0";
        src = pkgs-nodejs.fetchFromGitHub {
          owner = "nodejs";
          repo = "llhttp";
          tag = "release/v9.5.0";
          hash = "sha256-5wLmxEb7Ow+Se02Y3RHegQMhOSsMfpHGoH0XwqJaJRk=";
        };
      });
      zstd-patched = pkgs-nodejs.zstd.overrideAttrs (old: {
        version = "1.6.0";
        src = pkgs-nodejs.fetchFromGitHub {
          owner = "facebook";
          repo = "zstd";
          tag = "v1.6.0";
          hash = "sha256-bzIcrgp7uYeJ+LEv6Nb9Nd41jGfJvUvDZ0nxQBu5Tvo=";
        };
        # man-fix.patch backports facebook/zstd#4302, which is already in 1.6.0.
        patches = builtins.filter
          (p: builtins.baseNameOf (toString p) != "man-fix.patch")
          old.patches;
        # 1.6.0 moved the static-library check for tests out of CMakeLists.txt,
        # so nixpkgs' postPatch no longer removes it.
        postPatch = old.postPatch + ''
          substituteInPlace build/cmake/CMakeModules/ZstdBuild.cmake \
            --replace-fail 'message(SEND_ERROR "Static library required to build test suite")' ""
        '';
      });
      nodejs-shared-deps = {
        openssl = openssl-patched;
        llhttp = llhttp-patched;
        zstd = zstd-patched;
      };
      # Node 20.20.2 bundles Brotli 1.1.0; link against Brotli 1.2.1 via --shared-brotli.
      brotli-1_2_1 = pkgs-master.brotli.overrideAttrs (_: {
        version = "1.2.1";
        src = pkgs-master.fetchFromGitHub {
          owner = "google";
          repo = "brotli";
          tag = "v1.2.1";
          hash = "sha256-llY72cYffDv0ugsH0p89xIPEbElV4L8u7U/Fe8hT3gI=";
        };
      });
      nodejs-20 = pkgs-master.nodejs_20.overrideAttrs (old: {
        version = "20.20.2";
        src = pkgs-master.fetchurl {
          url = "https://nodejs.org/dist/v20.20.2/node-v20.20.2.tar.xz";
          hash = "sha256-eu6s24WCmeCaPgUQ1LuLJmkjiUqeOsAFi6idTs9KTMo=";
        };
        buildInputs = old.buildInputs ++ [ brotli-1_2_1 ];
        configureFlags = old.configureFlags ++ [
          "--shared-brotli"
          "--shared-brotli-libpath=${pkgs-master.lib.getLib brotli-1_2_1}/lib"
        ];
      });
      nodejs-22-slim = (pkgs-nodejs.nodejs-slim_22.override {
        callPackage = fn: args: pkgs-nodejs.callPackage fn (args // nodejs-shared-deps);
      }).overrideAttrs (_: {
        version = "22.24.0";
        src = pkgs-nodejs.fetchurl {
          url = "https://nodejs.org/dist/v22.24.0/node-v22.24.0.tar.xz";
          hash = "sha256-lhJqZCInpg3CwrMNje13EUHanhJpA2GObOKmrG1FIQI=";
        };
      });
      nodejs-22 = pkgs-nodejs.nodejs_22.override {
        nodejs-slim = nodejs-22-slim;
      };
      # Same brotli CVE patch nixpkgs applies to non-24 Node majors at this pin.
      brotli-patched = pkgs-nodejs.brotli.overrideAttrs (old: {
        patches = old.patches ++ [
          (pkgs-nodejs.fetchurl {
            url = "https://github.com/google/brotli/commit/0ed4268a4401abcb4472096340477cf4af7d1a2b.patch?full_index=1";
            hash = "sha256-1vliUJAAIj3vcGKVgim9CEV+XgMuftDR2U+3kLBUsfw=";
          })
        ];
      });
      nodejs-24-slim = (pkgs-nodejs.nodejs-slim_24.override {
        callPackage = fn: args: pkgs-nodejs.callPackage fn (args // nodejs-shared-deps // { brotli = brotli-patched; });
      }).overrideAttrs (old: {
        version = "24.24.0";
        src = pkgs-nodejs.fetchurl {
          url = "https://nodejs.org/dist/v24.24.0/node-v24.24.0.tar.xz";
          hash = "sha256-juRlK2EYLtN3DSDS0uOsnNq1cTKOvT8CiTWa4jkvu90=";
        };
        # 24.24.0 assumes the bundled libuv 1.52, but builds against nixpkgs' libuv 1.53.
        patches = (old.patches or [ ]) ++ [
          (pkgs-nodejs.path + "/pkgs/development/web/nodejs/fix-libuv-1.53-support.patch")
        ];
      });
      nodejs-24 = pkgs-nodejs.nodejs_24.override {
        nodejs-slim = nodejs-24-slim;
      };
      nodejs-26-slim = (pkgs-nodejs.nodejs-slim_26.override {
        callPackage = fn: args: pkgs-nodejs.callPackage fn (args // nodejs-shared-deps);
      }).overrideAttrs (old: {
        version = "26.15.1";
        src = pkgs-nodejs.fetchurl {
          url = "https://nodejs.org/dist/v26.15.1/node-v26.15.1.tar.xz";
          hash = "sha256-2MVkA//vtlQDNVQesDJho7sQetpvT1eYs5iQ81VW4fc=";
        };
        # gtest-integration-fix.patch backports nodejs/node#66735, which is already in 26.15.0+.
        patches = map
          (p: if builtins.baseNameOf (toString p) == "fix-libuv-1.53-support.patch" then ./patches/node26-fix-libuv-1.53-sockaddr.patch else p)
          (builtins.filter
            (p: builtins.baseNameOf (toString p) != "gtest-integration-fix.patch")
            (old.patches or [ ]));
      });
      nodejs-26 = pkgs-nodejs.nodejs_26.override {
        nodejs-slim = nodejs-26-slim;
      };
      deno-src = pkgs-nodejs.fetchFromGitHub {
        owner = "denoland";
        repo = "deno";
        tag = "v2.9.8";
        fetchSubmodules = true;
        hash = "sha256-piJetMgFpg8xzEveqRQEq4kJINaLRDOrHp7Nd0z8wok=";
      };
      deno-cargoDeps = pkgs-nodejs.rustPlatform.fetchCargoVendor {
        pname = "deno";
        version = "2.9.8";
        src = deno-src;
        hash = "sha256-LNYXzS0oespQMeT/1fGcOvaDy5ErVeY7jUPL19OgeZ4=";
      };
      deno = pkgs-nodejs.deno.overrideAttrs (_: {
        version = "2.9.8";
        src = deno-src;
        cargoDeps = deno-cargoDeps;
      });
      uv = pkgs-nodejs.uv;

      basePkgs = mkPkgs nixpkgs "x86_64-linux";
      pkgs = basePkgs.extend (_: _: {
        # Keep build-only Node dependencies from invalidating cached toolchains.
        dotnetCorePackages = basePkgs.dotnetCorePackages;
        swift = basePkgs.swift;
        nodejs-slim = nodejs-24-slim;
        nodejs = nodejs-24;
      });
      pkgs-aarch64-darwin = mkPkgs nixpkgs "aarch64-darwin";
      go_1_26 = pkgs.go_1_26;
      buildGo126Module = pkgs.buildGo126Module;
    in
    {
      overlays.default = final: prev: {
        moduleit = self.packages.${prev.system}.moduleit;

        lib = prev.lib // {
          mkWrapper-replit_ld_library_path = package: final.stdenvNoCC.mkDerivation {
            name = "${package.name}-wrapped";
            inherit (package) meta version;

            buildInputs = [ pkgs.makeWrapper ];
            buildCommand = ''
              if [ ! -d ${package}/bin ]; then
                echo "No bin directory found in ${package}"
                exit 1
              fi

              mkdir -p $out/bin

              for bin in ${package}/bin/*; do
                local binName=$(basename $bin)
                cat >$out/bin/$binName <<-EOF
              #!${final.bash}/bin/bash
              if [ -n "\''${REPLIT_LD_LIBRARY_PATH-}" ]; then
                if test "\''${REPLIT_RTLD_LOADER:-}" = "1" && test "\''${REPLIT_NIX_CHANNEL:-}" != "legacy"
                then
                  # activate RTLD loader!
                  export LD_AUDIT="${pkgs.replit-rtld-loader}/rtld_loader.so"
                else
                  export LD_LIBRARY_PATH="\$REPLIT_LD_LIBRARY_PATH:\$LD_LIBRARY_PATH"
                fi
              fi
              exec "$bin" "\$@"
              EOF
                chmod +x $out/bin/$binName
              done
            '';
          };
        };

      };
      formatter.x86_64-linux = pkgs.nixpkgs-fmt;
      formatter.aarch64-darwin = pkgs-aarch64-darwin.nixpkgs-fmt;
      packages.x86_64-linux = import ./pkgs {
        inherit pkgs self;
      };
      phony-oci-bundles = builtins.mapAttrs
        (id: _: self.packages.x86_64-linux."phony-oci-bundles.${id}")
        self.modules;
      lib.mkBundle = import ./pkgs/bundle/api.nix { inherit pkgs self; };
      checks.x86_64-linux =
        let
          nixFiles = pkgs.lib.fileset.fileFilter (file: file.hasExt "nix") ./.;
          nixAndShellFiles = pkgs.lib.fileset.fileFilter
            (file: file.hasExt "nix" || file.hasExt "sh")
            ./.;
          inTreeNixFiles = pkgs.lib.fileset.difference nixFiles ./pkgs/mk-phony-ocis/default.nix;
          bannedShellScriptFn = "writeShell" + "ScriptBin";
          inTreePattern =
            "builtins[.]get"
            + "Flake|(^|[^[:alnum:]_])get"
            + "Flake[[:space:]]|github:replit/"
            + "nixmodules/";
        in
        {
          format = pkgs.runCommand "nixmodules-format"
            {
              src = pkgs.lib.fileset.toSource {
                root = ./.;
                fileset = nixFiles;
              };
              nativeBuildInputs = [ pkgs.nixpkgs-fmt ];
            }
            ''
              nixpkgs-fmt --check "$src"
              touch "$out"
            '';
          no-write-shell-script-bin = pkgs.runCommand "nixmodules-no-write-shell-script-bin"
            {
              src = pkgs.lib.fileset.toSource {
                root = ./.;
                fileset = nixAndShellFiles;
              };
              nativeBuildInputs = [ pkgs.gnugrep ];
            }
            ''
              if grep -rn -- ${pkgs.lib.escapeShellArg bannedShellScriptFn} "$src" | grep -v "Please use writeShellApplication"; then
                echo "Please use writeShellApplication instead of ${bannedShellScriptFn}" >&2
                exit 1
              fi
              touch "$out"
            '';
          in-tree-modules = pkgs.runCommand "nixmodules-in-tree-modules"
            {
              src = pkgs.lib.fileset.toSource {
                root = ./.;
                fileset = inTreeNixFiles;
              };
              nativeBuildInputs = [ pkgs.gnugrep ];
            }
            ''
              if grep -rnE -- ${pkgs.lib.escapeShellArg inTreePattern} "$src"; then
                echo "Module implementations must be defined in-tree, not imported from old nixmodules flakes" >&2
                exit 1
              fi
              touch "$out"
            '';
          module-eval = pkgs.writeText "nixmodules-eval.json" (
            builtins.unsafeDiscardStringContext (builtins.toJSON {
              modules = self.modules;
              deploymentModules = self.deploymentModules;
              bundle = self.packages.x86_64-linux.bundle.drvPath;
            })
          );
          module-shell = import ./pkgs/moduleit/tests.nix { inherit pkgs; };
          module-registry =
            assert import ./scripts/module-registry-test.nix;
            assert builtins.attrNames self.modules == builtins.attrNames self.deploymentModules;
            assert builtins.attrNames self.activeModules == builtins.attrNames self.activeDeploymentModules;
            assert builtins.all
              (id:
                builtins.hasAttr id self.modules
                && builtins.hasAttr id self.deploymentModules
                && !(builtins.hasAttr id self.activeModules)
                && !(builtins.hasAttr id self.activeDeploymentModules))
              [ "docker" "zig-0.11" ];
            pkgs.writeText "module-registry-check" "ok";
          pip-user-site = pkgs.linkFarm "pip-user-site-check"
            (pkgs.lib.mapAttrsToList (name: path: { inherit name path; })
              (import ./pkgs/pip/tests.nix { inherit pkgs; }));
        };
      devShells.x86_64-linux.default = pkgs.mkShell {
        packages = with pkgs; [
          python311
          pigz
          coreutils
          findutils
          e2fsprogs
          gnutar
          gzip
        ];
      };
    } // (
      import ./pkgs/modules {
        inherit pkgs;
        inherit pkgs-24_11 pkgs-25_11;
        inherit pkgs-staging;
        inherit deno uv;
        inherit nodejs-20 nodejs-22 nodejs-24 nodejs-26;
        inherit go_1_26 buildGo126Module;
        inherit pkgs-php;
        inherit pkgs-docker pkgs-zig;
      }
    );
}
