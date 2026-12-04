{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.helium;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  hasExtensionPolicies = lib.any (
    extension: extension != null && extension.enable && extension.id != null
  ) (lib.attrValues cfg.extensions);

  nativeMessagingSource = "${cfg.finalNativeMessagingHosts}/etc/chromium/native-messaging-hosts";
in
{
  imports = [
    (import ../common.nix { inherit self; })
    ./darwin.nix
  ];

  config = lib.mkIf cfg.enable {
    home = {
      packages = [ cfg.finalPackage ];

      sessionVariables = lib.mkIf cfg.defaultBrowser {
        BROWSER = lib.mkDefault "helium";
      };

      file = lib.mkIf (cfg.nativeMessagingHosts != [ ] && isDarwin) {
        "Library/Application Support/net.imput.helium/NativeMessagingHosts" = {
          source = nativeMessagingSource;
          recursive = true;
        };
      };
    };

    xdg.configFile = lib.mkIf (cfg.nativeMessagingHosts != [ ] && !isDarwin) {
      "net.imput.helium/NativeMessagingHosts" = {
        source = nativeMessagingSource;
        recursive = true;
      };
    };

    xdg.mimeApps = lib.mkIf (cfg.defaultBrowser && !isDarwin) {
      enable = lib.mkDefault true;
      defaultApplications = lib.mkDefault (lib.genAttrs cfg.mimeTypes (_: "helium.desktop"));
    };

    warnings =
      lib.optionals (cfg.extraPolicies != { } && !isDarwin) [
        "programs.helium.extraPolicies has no effect in Home Manager on Linux; configure policies with helium.nixosModules.default at the NixOS level."
      ]
      ++ lib.optionals (hasExtensionPolicies && !isDarwin) [
        "programs.helium: Home Manager cannot apply Chromium extension policies on Linux; configure extensions with helium.nixosModules.default at the NixOS level."
      ]
      ++ lib.optionals (isDarwin && cfg.finalPolicyJson != "") [
        "programs.helium: macOS user defaults are recommended-level policies. Install a configuration profile if policies must be mandatory."
      ];
  };
}
