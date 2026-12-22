{ system ? builtins.currentSystem
, pkgs ? import ./nix/pinned-nixpkgs.nix { inherit system; } }:

with pkgs;

let
  demoapp = import ./default.nix { inherit pkgs; };
  inherit (demoapp) sandbox;
in

stdenvNoCC.mkDerivation {
  name = "shell";

  buildInputs = [
    bashInteractive gnutar
    (sandbox demoapp.bundleLock {})
    (sandbox demoapp.bundleEnv {})
    (sandbox demoapp.bundleEnv.wrappedRuby {})
  ] ++ demoapp.developmentDependencies;

  DEMOAPP_BUNDLE_ENV_PATH = demoapp.bundleEnv;

  IRBRC = pkgs.writeText "irbrc" ''
    # Set history file to be in location that doesn't violate the sandbox
    IRB.conf[:HISTORY_FILE] = '${toString ./.irb_history}'
  '';

  src = lib.sourceByRegex ./. ["^Gemfile$" "^Gemfile\.lock$" "^gemset\.nix$"];
}
