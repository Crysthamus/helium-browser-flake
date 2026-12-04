{
  pkgs,
  lib,
  package,
}:
pkgs.runCommand "helium-version"
  {
    nativeBuildInputs = [ pkgs.coreutils ];
  }
  ''
    export HOME=$(mktemp -d)
    ${lib.escapeShellArg "${package}/bin/helium"} --version > $out
    if grep -q -- '--ozone-platform-hint' ${lib.escapeShellArg "${package}/bin/helium"}; then
      echo "helium: the wrapper must not select an Ozone platform" >&2
      exit 1
    fi
  ''
