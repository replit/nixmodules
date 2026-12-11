{ system
, bash
, lib
, bundle
, coreutils
, findutils
, closureInfo
, squashfsTools
, diskName
}:

derivation {
  name = "nixmodules-bundle-image";
  builder = "${bash}/bin/bash";
  args = [ ./builder.sh ];
  inherit system;
  __structuredAttrs = true;
  unsafeDiscardReferences.out = true;
  env = {
    inherit bundle diskName;
    PATH = lib.makeBinPath [
      coreutils
      findutils
      squashfsTools
    ];
    diskClosureInfo = closureInfo { rootPaths = [ bundle ]; };
  };
}
