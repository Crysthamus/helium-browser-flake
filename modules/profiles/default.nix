{
  lib,
  ...
}:
let
  inherit (lib) mkOption types;

  settingsType = import ../settings/options.nix { inherit lib; };
  avatars = import ./avatars.nix;
in
{
  options.programs.helium.profiles = mkOption {
    type = types.attrsOf (
      types.submodule {
        options = {
          directory = mkOption {
            type = types.nullOr types.str;
            default = null;
            description = ''
              Profile directory under the user data directory. Defaults to the
              attribute name, however `default` maps to `Default`.
            '';
          };

          name = mkOption {
            type = types.str;
            description = "Profile name shown in the profile picker and menus.";
          };

          avatar = mkOption {
            type = types.nullOr (types.either (types.enum (lib.attrNames avatars)) types.path);
            default = null;
            example = "corgi";
            description = ''
                            Profile avatar: one of Chromium's built-in icons (`${lib.concatStringsSep "`, `" (lib.attrNames avatars)}`) or a path to a PNG or JPEG image.  
              	    '';
          };

          settings = mkOption {
            type = settingsType.type;
            default = { };
            description = ''
              Per-profile overrides of `programs.helium.settings`. Preferences
              are merged over the global settings. Settings stored in
              device-wide Local State are ignored here.
            '';
          };
        };
      }
    );
    default = { };
    description = ''
      Each profile can configure a directory, a name, an optional avatar, 
      and optional setting overrides. However they cannot modify system
      policies or extensions.
    '';
  };
}
