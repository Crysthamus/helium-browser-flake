{
  pkgs,
  lib,
  self,
  home-manager,
}:
let
  ublockId = "blockjmkbacgjkknlgpkjjiijinjdanf";
  nativeHost = import ./native-host.nix {
    inherit pkgs lib;
    allowedOrigins = [ ublockId ];
  };

  configuration = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      self.homeModules.helium
      {
        home = {
          username = "test";
          homeDirectory = "/Users/test";
          stateVersion = "24.11";
        };

        programs.helium = {
          enable = true;
          defaultBrowser = true;
          nativeMessagingHosts = [ nativeHost.package ];
          extraPolicies.TestPolicy = 1;
          preferences."test.preference" = true;
          extensions.uBlockOrigin = {
            enable = true;
            settings.prefetchingDisabled = true;
          };
        };
      }
    ];
  };

  defaults = configuration.config.targets.darwin.defaults;
  activation = configuration.config.home.activation;
  warnings = configuration.config.warnings;
  nativeMessagingFiles = builtins.filter (name: lib.hasInfix "NativeMessagingHosts" name) (
    builtins.attrNames configuration.config.home.file
  );

  inherit (import ./assert.nix { prefix = "helium Darwin"; }) assertEq;

  checks = [
    (assertEq "chrome policy is written to the bundle domain" 1 defaults."net.imput.helium".TestPolicy)
    (assertEq "extension policy uses the extension domain" [
      [
        "prefetchingDisabled"
        "true"
      ]
    ] defaults."net.imput.helium.extensions.${ublockId}".userSettings)
    (assertEq "app link activation exists" true (builtins.hasAttr "linkHeliumApp" activation))
    (assertEq "preference merge activation exists" true (
      builtins.hasAttr "mergeHeliumPreferences" activation
    ))
    (assertEq "default browser activation exists" true (
      builtins.hasAttr "setDefaultBrowser" activation
    ))
    (assertEq "native messaging hosts use the Helium profile" true (
      lib.any (lib.hasInfix "Library/Application Support/net.imput.helium/NativeMessagingHosts") nativeMessagingFiles
    ))
    (assertEq "recommended-level policy caveat is warned" true (
      lib.any (lib.hasInfix "recommended-level") warnings
    ))
  ];
in
pkgs.runCommand "helium-darwin-eval" { } ''
  echo ${lib.escapeShellArg (builtins.toJSON (builtins.deepSeq checks true))} > $out
''
