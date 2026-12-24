{ bun
, fetchurl
}:

# nixpkgs still ships Bun 1.4.x. Pin the official 1.5 release until it lands
# there, reusing nixpkgs' packaging. Module outputs are x86_64-linux only.
bun.overrideAttrs (finalAttrs: _: {
  version = "1.5.0";
  src = fetchurl {
    url = "https://github.com/oven-sh/bun/releases/download/bun-v${finalAttrs.version}/bun-linux-x64-baseline.zip";
    hash = "sha256-leV+7L4V1FcLA1O60Onu4zZWyKTlM67oZ3ga2+LacB0=";
  };
})
