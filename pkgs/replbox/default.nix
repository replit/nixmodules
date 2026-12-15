{ lib
, stdenv
, fetchFromGitHub
, fetchYarnDeps
, yarnConfigHook
, nodejs
, makeWrapper
}:
stdenv.mkDerivation {
  pname = "replbox";
  version = "3.0.0";

  src = fetchFromGitHub {
    owner = "replit";
    repo = "replbox";
    rev = "7f7873f2f2181ed0368aa6709218e06a4af3cc51";
    sha256 = "0bhm31rr9l2kgc44m6s2583h2ql3bg5dzham6zrxlmkfms82rg63";
  };

  offlineCache = fetchYarnDeps {
    yarnLock = ./yarn.lock;
    hash = "sha256-AQ7d+EL41Gcz5ejO9mWgCRSajoozVTm2aC2K93CyTdc=";
  };

  nativeBuildInputs = [
    yarnConfigHook
    nodejs
    makeWrapper
  ];

  postPatch = ''
    cp ${./package.json} package.json
    cp ${./yarn.lock} yarn.lock
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p $out/libexec/replbox $out/bin
    cp -r . $out/libexec/replbox/
    makeWrapper ${nodejs}/bin/node $out/bin/replit-replbox \
      --add-flags "$out/libexec/replbox/replbox.js"

    runHook postInstall
  '';

  meta.license = lib.licenses.unfree;
}
