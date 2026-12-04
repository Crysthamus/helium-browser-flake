{
  pkgs,
  lib,
  self,
  home-manager,
}:
let
  nativeHost = import ./native-host.nix {
    inherit pkgs lib;
    allowedOrigins = [ "blockjmkbacgjkknlgpkjjiijinjdanf" ];
  };

  configuration = home-manager.lib.homeManagerConfiguration {
    inherit pkgs;
    modules = [
      self.homeModules.helium
      {
        home = {
          username = "test";
          homeDirectory = "/home/test";
          stateVersion = "24.11";
        };

        programs.helium = {
          enable = true;
          defaultBrowser = true;
          nativeMessagingHosts = [ nativeHost.package ];
          preferences."test.preference" = true;
          extensions.uBlockOrigin.enable = true;
          extensions.packaged = {
            enable = true;
            path = pkgs.hello;
          };
        };
      }
    ];
  };

  nativeMessagingFiles = builtins.filter (name: lib.hasInfix "NativeMessagingHosts" name) (
    builtins.attrNames configuration.config.home.file
    ++ builtins.attrNames configuration.config.xdg.configFile
  );

  result =
    assert nativeMessagingFiles != [ ];
    {
      packages = map (package: package.name) configuration.config.home.packages;
      browser = configuration.config.home.sessionVariables.BROWSER or null;
      mime = configuration.config.xdg.mimeApps.defaultApplications or { };
      inherit nativeMessagingFiles;
      warnings = configuration.config.warnings;
    };
in
pkgs.runCommand "helium-home-manager-eval" { } ''
  echo ${lib.escapeShellArg (builtins.toJSON result)} > $out
''
