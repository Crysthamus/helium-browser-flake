{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.helium;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  policies = if cfg.finalPolicyJson != "" then builtins.fromJSON cfg.finalPolicyJson else { };
  extensionPolicies = policies."3rdparty".extensions or { };
  chromePolicies = builtins.removeAttrs policies [ "3rdparty" ];

  app = "${cfg.finalPackage}/Applications/Helium.app";
in
{
  config = lib.mkIf (cfg.enable && isDarwin) {
    home = {
      packages = lib.optional cfg.defaultBrowser pkgs.defaultbrowser;

      activation = {
        linkHeliumApp = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          run mkdir -p "$HOME/Applications"
          run ln -sfn ${lib.escapeShellArg app} "$HOME/Applications/Helium.app"
        '';

        mergeHeliumPreferences = lib.hm.dag.entryAfter [ "linkHeliumApp" ] ''
          run ${cfg.finalPackage.passthru.prepareProfile} || true
        '';

        setDefaultBrowser = lib.mkIf cfg.defaultBrowser (
          lib.hm.dag.entryAfter [ "linkHeliumApp" ] ''
            run /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$HOME/Applications/Helium.app" || true
            run ${lib.getExe pkgs.defaultbrowser} helium || true
          ''
        );
      };
    };

    targets.darwin.defaults = {
      "net.imput.helium" = chromePolicies;
    }
    // lib.mapAttrs' (
      id: attrs: lib.nameValuePair "net.imput.helium.extensions.${id}" attrs
    ) extensionPolicies;
  };
}
