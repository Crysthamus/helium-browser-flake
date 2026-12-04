{ config, lib, ... }:
let
  inherit (lib)
    mkOption
    types
    ;

  settingsType = import ./options.nix { inherit lib; };
  settingsValues = import ./values.nix { inherit lib; };

  cfg = config.programs.helium;
  values = settingsValues.mkValues cfg.settings;
in
{
  options.programs.helium = {
    settings = mkOption {
      type = settingsType.type;
      default = { };
      description = ''
        Typed browser settings that are mapped to Chromium and Helium preferences.
      '';
    };

    settingsPreferences = mkOption {
      type = types.attrsOf types.json;
      internal = true;
      readOnly = true;
      description = "Preferences generated from `settings`.";
    };

    settingsLocalState = mkOption {
      type = types.attrsOf types.json;
      internal = true;
      readOnly = true;
      description = "Local State values generated from `settings`.";
    };
  };

  config.programs.helium = {
    settingsPreferences = values.preferences;
    settingsLocalState = values.localState;
  };
}
