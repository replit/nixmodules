{ system, bash, lib, bundle-image, coreutils, gnutar, pigz }:

derivation {
  name = "nixmodules-bundle-image-tarball";
  builder = "${bash}/bin/bash";
  args = [ ./builder.sh ];
  inherit system;
  __structuredAttrs = true;
  unsafeDiscardReferences.out = true;
  env = {
    PATH = lib.makeBinPath [
      coreutils
      gnutar
      pigz
    ];
    inherit bundle-image;
  };
}
