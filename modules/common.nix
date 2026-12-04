{ self }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib)
    all
    any
    attrValues
    filterAttrs
    foldl'
    hasInfix
    hasPrefix
    length
    literalExpression
    mapAttrsToList
    mkEnableOption
    mkOption
    optional
    optionalAttrs
    optionalString
    recursiveUpdate
    setAttrByPath
    types
    unique
    ;

  cfg = config.programs.helium;

  helpers = import ./lib.nix { inherit lib; };
  settingsValues = import ./settings/values.nix { inherit lib; };
  avatars = import ./profiles/avatars.nix;
  uBlockOriginPreset = import ./extensions/ublock-origin.nix { inherit lib; };

  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;

  defaultPackage = pkgs.callPackage "${self}/package.nix" {
    inherit (cfg) enableWidevine;
  };

  mimeTypes = [
    "application/pdf"
    "application/rdf+xml"
    "application/rss+xml"
    "application/xhtml+xml"
    "application/xhtml_xml"
    "application/xml"
    "image/gif"
    "image/jpeg"
    "image/png"
    "image/webp"
    "text/html"
    "text/xml"
    "x-scheme-handler/http"
    "x-scheme-handler/https"
  ];

  uBlockOrigin = cfg.extensions.uBlockOrigin;
  uBlockOriginDisabled = uBlockOrigin != null && !uBlockOrigin.enable;
  uBlockOriginPreferences = optionalAttrs uBlockOriginDisabled (
    setAttrByPath [ "extensions" "settings" uBlockOriginPreset.id "disable_reasons" ] [ 1 ]
  );
  unpinExtensions = optional (uBlockOrigin != null && !uBlockOrigin.pin) uBlockOriginPreset.id;
  pinExtensions = optional (
    uBlockOrigin != null && uBlockOrigin.enable && uBlockOrigin.pin
  ) uBlockOriginPreset.id;

  enabledExtensions = filterAttrs (
    _: extension: extension != null && extension.enable
  ) cfg.extensions;
  enabledWithId = filterAttrs (_: extension: extension.id != null) enabledExtensions;
  enabledIds = map (extension: extension.id) (attrValues enabledWithId);

  avatarIsBuiltin =
    profile: builtins.isString profile.avatar && builtins.hasAttr profile.avatar avatars;

  profileList = mapAttrsToList (
    key: profile:
    let
      directory =
        if profile.directory != null then
          profile.directory
        else if key == "default" then
          "Default"
        else
          key;
      builtin = avatarIsBuiltin profile;
      profileValues = settingsValues.mkValues profile.settings;
    in
    {
      inherit directory builtin;
      inherit (profile) avatar name;
      preferences = recursiveUpdate cfg.finalPreferences (
        helpers.expandPreferences profileValues.preferences
      );
      customWords =
        if profileValues.customWords != null then
          profileValues.customWords
        else
          cfg.settings.languages.spellCheck.customWords;
      localStateIgnored = profileValues.localState != { };
      avatarFile = if profile.avatar != null && !builtin then profile.avatar else null;
    }
  ) cfg.profiles;

  profileLocalState = foldl' (
    acc: profile:
    recursiveUpdate acc (
      setAttrByPath [ "profile" "info_cache" profile.directory ] (
        {
          inherit (profile) name;
          is_using_default_name = false;
        }
        // optionalAttrs (profile.avatar != null) {
          is_using_default_avatar = false;
        }
        // (
          if profile.builtin then
            {
              avatar_icon = "chrome://theme/IDR_PROFILE_AVATAR_${toString avatars.${profile.avatar}}";
              use_gaia_picture = false;
            }
          else if profile.avatarFile != null then
            {
              use_gaia_picture = true;
              gaia_picture_file_name = "Custom Avatar Picture.png";
            }
          else
            { }
        )
      )
    )
  ) { } profileList;

  allSettings = [ cfg.settings ] ++ map (profile: profile.settings) (attrValues cfg.profiles);
  profileDirectories = map (profile: profile.directory) profileList;

  allSettingsSatisfy = predicate: all predicate allSettings;
  allProfilesSatisfy = predicate: all predicate profileList;
  anySetting = predicate: any predicate allSettings;
in
{
  options.programs.helium = {
    enable = mkEnableOption "Helium configuration";

    package = mkOption {
      type = types.package;
      default = defaultPackage;
      defaultText = literalExpression ''pkgs.callPackage "''${self}/package.nix" { }'';
      description = ''
        The Helium package to configure, it defaults to the flake's package built
        with the evaluating `pkgs`
      '';
    };

    enableWidevine = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Enable Widevine support on Linux. Sadly this has no effect on macOS.
      '';
    };

    defaultBrowser = mkOption {
      type = types.bool;
      default = false;
      description = ''
        Sets up Helium as the default browser.
      '';
    };

    flags = mkOption {
      type = types.listOf types.str;
      default = [ ];
      example = [ "--enable-features=WaylandWindowDecorations" ];
      description = ''
        Extra command-line flags. Each list element is passed as one argument.
      '';
    };

    extraPolicies = mkOption {
      type = types.attrsOf types.json;
      default = { };
      example = {
        RestoreOnStartup = 1;
      };
      description = ''
        These Chromium policies are merged AFTER the generated ones.
      '';
    };

    preferences = mkOption {
      type = types.attrsOf types.json;
      default = { };
      example = {
        "bookmark_bar.show_tab_groups" = false;
      };
      description = ''
        Preferences that are merged over `settings` into the profile's
        `Default/Preferences` before the browser starts.
      '';
    };

    nativeMessagingHosts = mkOption {
      type = types.listOf types.package;
      default = [ ];
      example = literalExpression ''
        [
          pkgs.keepassxc
        ]
      '';
      description = ''
        Packages containing Chromium native-messaging host manifests under
        `/etc/chromium/native-messaging-hosts`.
      '';
    };

    finalPackage = mkOption {
      type = types.package;
      internal = true;
      readOnly = true;
      description = "Package with flags, preferences, and path extensions applied.";
    };

    finalPolicyJson = mkOption {
      type = types.str;
      internal = true;
      readOnly = true;
      description = "Generated policy JSON, or an empty string when no policies exist.";
    };

    finalPreferences = mkOption {
      type = types.attrsOf types.json;
      internal = true;
      readOnly = true;
      description = "Preferences merged into the profile.";
    };

    finalLocalState = mkOption {
      type = types.attrsOf types.json;
      internal = true;
      readOnly = true;
      description = "Local State values merged into the user data directory.";
    };

    finalNativeMessagingHosts = mkOption {
      type = types.package;
      internal = true;
      readOnly = true;
      description = "Joined package containing native-messaging host manifests.";
    };

    mimeTypes = mkOption {
      type = types.listOf types.str;
      internal = true;
      readOnly = true;
      description = "MIME types associated with Helium when it is the default browser.";
    };
  };

  imports = [
    ./extensions
    ./settings
    ./profiles
  ];

  config = {
    programs.helium = {
      inherit mimeTypes;

      finalPreferences = recursiveUpdate (recursiveUpdate (helpers.expandPreferences cfg.settingsPreferences) uBlockOriginPreferences) (
        helpers.expandPreferences cfg.preferences
      );

      finalLocalState = recursiveUpdate (helpers.expandPreferences cfg.settingsLocalState) profileLocalState;

      finalNativeMessagingHosts = pkgs.symlinkJoin {
        name = "helium-native-messaging-hosts";
        paths = unique cfg.nativeMessagingHosts;
      };

      finalPolicyJson =
        let
          policies = helpers.mkPolicies {
            inherit (cfg) extensions extraPolicies;
          };
        in
        optionalString (policies != { }) (helpers.toJsonFile policies);

      finalPackage = import ./wrapper.nix {
        inherit pkgs lib isDarwin;
        inherit (cfg) package;
        manageProfile = cfg.enable;
        flags = cfg.flags ++ helpers.loadExtensionFlags cfg.extensions;
        preferences = cfg.finalPreferences;
        localState = cfg.finalLocalState;
        customWords = cfg.settings.languages.spellCheck.customWords;
        profiles = map (profile: {
          inherit (profile)
            directory
            avatarFile
            preferences
            customWords
            ;
        }) profileList;
        inherit unpinExtensions pinExtensions;
      };
    };

    assertions = [
      {
        assertion = all (extension: extension.id != null || extension.path != null) (
          attrValues enabledExtensions
        );
        message = "programs.helium.extensions: every enabled extension needs an `id` or a `path`.";
      }
      {
        assertion = all (extension: !extension.pin || extension.id != null) (attrValues enabledExtensions);
        message = "programs.helium.extensions: `pin = true` requires an `id`.";
      }
      {
        assertion = all (
          extension: extension.toManagedSettings extension.settings == { } || extension.id != null
        ) (attrValues enabledExtensions);
        message = "programs.helium.extensions: non-empty `settings` requires an `id`.";
      }
      {
        assertion = length enabledIds == length (unique enabledIds);
        message = "programs.helium.extensions: enabled extensions must not share an `id`.";
      }
      {
        assertion = all (extension: extension.path == null || hasPrefix "/" (toString extension.path)) (
          attrValues enabledExtensions
        );
        message = "programs.helium.extensions: `path` must resolve to an absolute directory path.";
      }
      {
        assertion = allSettingsSatisfy (
          settings:
          let
            words = settings.languages.spellCheck.customWords;
          in
          words == null
          || all (
            word:
            word != ""
            && !(hasInfix "\n" word)
            && !(hasInfix "\r" word)
            && builtins.stringLength word <= 99
            && builtins.match "[[:space:]].*|.*[[:space:]]" word == null
          ) words
        );
        message = "programs.helium.settings.languages.spellCheck.customWords: words must be non-empty, single-line, at most 99 bytes, and have no leading or trailing whitespace.";
      }
      {
        assertion = all (extension: extension.path == null || !(hasInfix "," (toString extension.path))) (
          attrValues enabledExtensions
        );
        message = "programs.helium.extensions: paths containing commas cannot be used with --load-extension.";
      }
      {
        assertion = length profileDirectories == length (unique profileDirectories);
        message = "programs.helium.profiles: profile directories must be unique.";
      }
      {
        assertion = allProfilesSatisfy (
          profile: builtins.match "[A-Za-z0-9 ._-]+" profile.directory != null
        );
        message = "programs.helium.profiles: `directory` may only contain letters, digits, spaces, dots, underscores, and hyphens.";
      }
      {
        assertion = allProfilesSatisfy (profile: profile.directory != "." && profile.directory != "..");
        message = "programs.helium.profiles: `directory` must not be `.` or `..`.";
      }
      {
        assertion = allSettingsSatisfy (
          settings: settings.appearance.homeButton.page != "url" || settings.appearance.homeButton.url != null
        );
        message = "programs.helium.settings: `appearance.homeButton.url` is required when `homeButton.page = \"url\"`.";
      }
      {
        assertion = allSettingsSatisfy (
          settings: settings.behavior.startup != "urls" || settings.behavior.startupUrls != [ ]
        );
        message = "programs.helium.settings: `behavior.startupUrls` must not be empty when `behavior.startup = \"urls\"`.";
      }
      {
        assertion = allSettingsSatisfy (
          settings:
          let
            server = settings.privacy.heliumServices.pushServer;
          in
          server == null
          || server == ""
          || builtins.match "(wss://.+|ws://(localhost|127[.]0[.]0[.]1)(:[0-9]+)?(/.*)?)" server != null
        );
        message = "programs.helium.settings: `privacy.heliumServices.pushServer` must be a `wss://` URL or a localhost `ws://` URL.";
      }
      {
        assertion = allSettingsSatisfy (
          settings:
          settings.appearance.theme.color == null
          || builtins.match "#[0-9a-fA-F]{6}" settings.appearance.theme.color != null
        );
        message = "programs.helium.settings: `appearance.theme.color` must be `#rrggbb`.";
      }
      {
        assertion = allSettingsSatisfy (
          settings: !(settings.appearance.theme.color != null && settings.appearance.theme.grayscale == true)
        );
        message = "programs.helium.settings: `appearance.theme.color` cannot be combined with `grayscale = true`.";
      }
      {
        assertion = allSettingsSatisfy (
          settings:
          let
            origin = settings.privacy.heliumServices.originOverride;
          in
          origin == null || origin == "" || builtins.match "https://[^/]+(/.*)?" origin != null
        );
        message = "programs.helium.settings: `privacy.heliumServices.originOverride` must be an HTTPS URL.";
      }
      {
        assertion = allProfilesSatisfy (
          profile: profile.avatar == null || profile.builtin || hasPrefix "/" (toString profile.avatar)
        );
        message = "programs.helium.profiles: avatar paths must be absolute.";
      }
      {
        assertion = allProfilesSatisfy (profile: profile.name != "");
        message = "programs.helium.profiles: `name` must not be empty.";
      }
    ];

    warnings =
      optional (cfg.enableWidevine && isDarwin) "programs.helium.enableWidevine has no effect on macOS."
      ++ optional (
        !isDarwin && anySetting (settings: settings.appearance.window.nativeMaterials == true)
      ) "programs.helium.settings: `appearance.window.nativeMaterials` has no effect outside macOS."
      ++
        optional
          (
            isDarwin
            && anySetting (
              settings:
              settings.appearance.window.systemTitleBar != null || settings.appearance.theme.systemTheme != null
            )
          )
          "programs.helium.settings: `appearance.window.systemTitleBar` and `appearance.theme.systemTheme` are Linux-only and have no effect on macOS."
      ++ optional (
        !isDarwin && anySetting (settings: settings.accessibility.tabsToLinks != null)
      ) "programs.helium.settings: `accessibility.tabsToLinks` is macOS-only and has no effect on Linux."
      ++
        optional
          (isDarwin && anySetting (settings: settings.accessibility.overscrollHistoryNavigation != null))
          "programs.helium.settings: `accessibility.overscrollHistoryNavigation` is Linux-only and has no effect on macOS."
      ++ optional (anySetting (
        settings:
        settings.appearance.toolbar.showNewTab != null
        && settings.appearance.layout != null
        && settings.appearance.layout != "dynamic"
      )) "programs.helium.settings: `appearance.toolbar.showNewTab` only affects the Dynamic layout."
      ++
        optional
          (anySetting (
            settings:
            settings.privacy.heliumServices.pushServer != null
            && settings.privacy.heliumServices.webPush != true
          ))
          "programs.helium.settings: `privacy.heliumServices.pushServer` has no effect unless `webPush = true`."
      ++
        optional
          (anySetting (
            settings:
            settings.appearance.theme.systemTheme != null
            && (settings.appearance.theme.color != null || settings.appearance.theme.grayscale == true)
          ))
          "programs.helium.settings: `appearance.theme.systemTheme` has no effect with `theme.color` or `theme.grayscale = true`."
      ++
        optional (any (profile: profile.localStateIgnored) profileList)
          "programs.helium.profiles: settings stored in Local State are device-wide and are ignored in per-profile `settings`.";
  };
}
