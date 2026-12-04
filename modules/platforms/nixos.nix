{ self }:
{
  config,
  lib,
  ...
}:
let
  cfg = config.programs.helium;
in
{
  imports = [ (import ../common.nix { inherit self; }) ];

  config = lib.mkIf cfg.enable {
    environment = {
      systemPackages = [ cfg.finalPackage ];

      etc."chromium/policies/managed/helium.json" = lib.mkIf (cfg.finalPolicyJson != "") {
        text = cfg.finalPolicyJson;
      };

      etc."chromium/native-messaging-hosts" = lib.mkIf (cfg.nativeMessagingHosts != [ ]) {
        source = "${cfg.finalNativeMessagingHosts}/etc/chromium/native-messaging-hosts";
      };

      sessionVariables = lib.mkIf cfg.defaultBrowser {
        BROWSER = lib.mkDefault "helium";
      };
    };

    xdg.mime.defaultApplications = lib.mkIf cfg.defaultBrowser (
      lib.mkDefault (lib.genAttrs cfg.mimeTypes (_: "helium.desktop"))
    );
  };
}
