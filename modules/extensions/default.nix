{ lib, ... }:
let
  inherit (lib)
    mkOption
    types
    ;

  uBlockOriginPreset = import ./ublock-origin.nix { inherit lib; };

  mkExtensionModule = preset: _: {
    options = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = ''
          Enables the extension.
        '';
      };

      id = mkOption {
        type = types.nullOr (types.strMatching "[a-p]{32}");
        default = preset.id or null;
        description = ''
          The extension ID is 32 characters long and can 
          only contain letters `a` through `p`.
        '';
      };

      path = mkOption {
        type = types.nullOr (types.either types.path (types.either types.str types.package));
        default = null;
        description = ''
          Path to the unpacked extension directory. These extensions are 
          loaded with `--load-extension`.
        '';
      };

      install = mkOption {
        type = types.bool;
        default = preset.install or true;
        description = ''
          Force-installs the extensions through 
          `ExtensionInstallForcelist`.
        '';
      };

      pin = mkOption {
        type = types.bool;
        default = false;
        description = ''
          Pins the extension.
        '';
      };

      settings = mkOption {
        type = types.submodule {
          freeformType = types.attrsOf types.json;
          options = preset.settingsOptions or { };
        };
        default = { };
        description = ''
          Useful for extensions with `managed_scheme`, it allows
          you to configure them right from nix.
        '';
      };

      toManagedSettings = mkOption {
        type = types.functionTo (types.attrsOf types.json);
        default = preset.toManagedSettings or (settings: settings);
        internal = true;
        description = "Maps typed settings to managed-storage policy values.";
      };
    };
  };
in
{
  options.programs.helium.extensions = mkOption {
    type = types.submodule {
      freeformType = types.attrsOf (types.submodule (mkExtensionModule { }));
      options.uBlockOrigin = mkOption {
        type = types.nullOr (types.submodule (mkExtensionModule uBlockOriginPreset));
        default = null;
        description = "Configuration for Helium's built-in uBlock Origin component.";
      };
    };
    default = { };
    description = ''
      This permits the use of extension presets (like uBlockOrigin), chrome web
      store extensions and unpacked extensions. Simply defining an entry
      installs and enables it.
    '';
  };
}
