{
  pkgs,
  lib,
  allowedOrigins ? [ ],
}:
let
  name = "com.example.helium";

  manifest = {
    inherit name;
    description = "Helium native messaging test host";
    path = "${pkgs.hello}/bin/hello";
    type = "stdio";
    allowed_origins = map (id: "chrome-extension://${id}/") allowedOrigins;
  };
in
{
  inherit name;
  package = pkgs.runCommand "helium-test-native-host" { } ''
    mkdir -p $out/etc/chromium/native-messaging-hosts
    printf '%s\n' ${lib.escapeShellArg (builtins.toJSON manifest)} \
      > $out/etc/chromium/native-messaging-hosts/${name}.json
  '';
}
