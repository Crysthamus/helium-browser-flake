{ pkgs, lib }:
let
  helpers = import ../modules/lib.nix { inherit lib; };
  ublockOrigin = import ../modules/extensions/ublock-origin.nix { inherit lib; };

  inherit (helpers)
    expandPreferences
    loadExtensionFlags
    mkPolicies
    toJsonFile
    ;

  inherit (import ./assert.nix { prefix = "helium"; }) assertEq;

  storeId = "eimadpbcbfnmbkopoojfekhnkhdbieeh";
  unmanagedId = "dbepggeogbaibhgnhhndojpepiihcmeb";
  configuredId = "blockjmkbacgjkknlgpkjjiijinjdanf";
  disabledId = "nngceckbapebfimnlniiiahkandclblb";

  policies = mkPolicies {
    extensions = {
      store = {
        enable = true;
        id = storeId;
        install = true;
        pin = false;
      };
      unmanaged = {
        enable = true;
        id = unmanagedId;
        install = false;
        pin = true;
      };
      configured = {
        enable = true;
        id = configuredId;
        install = false;
        settings.filterLists = [ "ublock-filters" ];
      };
      path = {
        enable = true;
        path = "/tmp/ext";
        install = false;
      };
      disabled = {
        enable = false;
        id = disabledId;
      };
    };
    extraPolicies.RestoreOnStartup = 1;
  };

  noSettings = mkPolicies {
    extensions.store = {
      enable = true;
      id = storeId;
      install = true;
    };
  };

  overridden = mkPolicies {
    extensions.store = {
      enable = true;
      id = storeId;
      install = true;
      pin = true;
    };
    extraPolicies.ExtensionSettings.${storeId}.toolbar_pin = "default_unpinned";
  };

  pathFlags = loadExtensionFlags {
    a = {
      enable = true;
      path = "/a";
      install = false;
    };
    b = {
      enable = true;
      path = "/b";
    };
    c = {
      enable = false;
      path = "/c";
    };
    d = {
      enable = true;
      path = "/a";
    };
  };

  disabledPolicies = mkPolicies {
    extensions.disabled = {
      enable = false;
      id = disabledId;
    };
  };

  packagePathFlags = loadExtensionFlags {
    packaged = {
      enable = true;
      path = pkgs.hello;
    };
  };

  defaultEnabledPolicies = mkPolicies {
    extensions.default = {
      id = storeId;
    };
  };

  nullPresetPolicies = mkPolicies {
    extensions.uBlockOrigin = null;
  };

  nullPresetFlags = loadExtensionFlags {
    uBlockOrigin = null;
  };

  json = toJsonFile { a = 1; };

  expandedPreferences = expandPreferences {
    "browser.show_home_button" = true;
    "partition.default_zoom_level" = {
      x = 1.1;
    };
    helium.browser.layout = 2;
  };

  userSettingsToAttrs =
    entries:
    builtins.listToAttrs (
      map (entry: {
        name = builtins.elemAt entry 0;
        value = builtins.elemAt entry 1;
      }) entries
    );

  ublockDefaults = lib.mapAttrs (_: option: option.default) ublockOrigin.settingsOptions;
  ublockManaged = ublockOrigin.toManagedSettings (
    ublockDefaults
    // {
      prefetchingDisabled = true;
      uiTheme = "dark";
      accentColor = "#aca0f7";
      largeMediaSize = 50;
      parseCosmeticFilters = true;
      filterLists = [
        "ublock-filters"
        "https://example.org/my-filter-list.txt"
      ];
      filters = [ "||ads.example.org^" ];
      dynamicFilteringRules = [ "example.com * * block" ];
      advancedSettings.disableWebAssembly = true;
      disableDashboard = true;
      disabledPopupPanelParts = [ "globalStats" ];
      additionalTrustedSiteDirectives = [ "example.net" ];
    }
  );
  ublockUserSettings = userSettingsToAttrs ublockManaged.userSettings;

  ublockSwitchSettings = ublockOrigin.toManagedSettings (
    ublockDefaults
    // {
      noCSPReports = true;
      noCosmeticFiltering = false;
      largeMediaSize = 256;
      noRemoteFonts = true;
      noScripting = false;
      hostnameSwitches = [ "no-scripting: example.com true" ];
    }
  );
  ublockSwitchAdmin = builtins.fromJSON ublockSwitchSettings.adminSettings;
  ublockSwitchUserSettings = userSettingsToAttrs ublockSwitchSettings.userSettings;

  ublockAllFalseSettings = ublockOrigin.toManagedSettings (
    ublockDefaults
    // {
      noCSPReports = false;
      noCosmeticFiltering = false;
      noRemoteFonts = false;
      noScripting = false;
    }
  );
  ublockAllFalseAdmin = builtins.fromJSON ublockAllFalseSettings.adminSettings;

  ublockClearSwitches = ublockOrigin.toManagedSettings (
    ublockDefaults // { hostnameSwitches = [ ]; }
  );

  ublockClearWithTypedSwitch = ublockOrigin.toManagedSettings (
    ublockDefaults
    // {
      hostnameSwitches = [ ];
      noScripting = true;
    }
  );

  checks = [
    (assertEq "store extensions use ExtensionInstallForcelist" [
      storeId
    ] policies.ExtensionInstallForcelist)
    (assertEq "installation_mode is not emitted" false (
      builtins.hasAttr "installation_mode" policies.ExtensionSettings.${storeId}
    ))
    (assertEq "update_url is not emitted" false (
      builtins.hasAttr "update_url" policies.ExtensionSettings.${storeId}
    ))
    (assertEq "pin=false emits default_unpinned" "default_unpinned"
      policies.ExtensionSettings.${storeId}.toolbar_pin
    )
    (assertEq "install=false is not force-installed" false (
      lib.elem unmanagedId policies.ExtensionInstallForcelist
    ))
    (assertEq "pin=true emits force_pinned" "force_pinned"
      policies.ExtensionSettings.${unmanagedId}.toolbar_pin
    )
    (assertEq "settings map to 3rdparty by extension id" [
      "ublock-filters"
    ] policies."3rdparty".extensions.${configuredId}.filterLists)
    (assertEq "empty settings emit no 3rdparty" false (builtins.hasAttr "3rdparty" noSettings))
    (assertEq "declared extensions are force-installed by default" [
      storeId
    ] defaultEnabledPolicies.ExtensionInstallForcelist)
    (assertEq "unset presets emit no policy" { } nullPresetPolicies)
    (assertEq "unset presets emit no flag" [ ] nullPresetFlags)
    (assertEq "extraPolicies wins" "default_unpinned"
      overridden.ExtensionSettings.${storeId}.toolbar_pin
    )
    (assertEq "extraPolicies adds unmodelled keys" 1 policies.RestoreOnStartup)
    (assertEq "path extensions produce one flag" [ "--load-extension=/a,/b" ] pathFlags)
    (assertEq "package paths produce a load flag" [ "--load-extension=${pkgs.hello}" ] packagePathFlags)
    (assertEq "disabled extension emits no policy" false (
      builtins.hasAttr "ExtensionSettings" disabledPolicies
    ))
    (assertEq "disabled extension emits no flag" [ ] (loadExtensionFlags {
      disabled = {
        enable = false;
        path = "/x";
      };
    }))
    (assertEq "dotted preferences become nested objects" {
      browser.show_home_button = true;
      partition.default_zoom_level = {
        x = 1.1;
      };
      helium.browser.layout = 2;
    } expandedPreferences)
    (assertEq "toJsonFile has exactly one trailing newline" true (
      lib.hasSuffix "\n" json && !(lib.hasSuffix "\n\n" json)
    ))
    (assertEq "ublock defaults leave managed storage empty" { } (
      ublockOrigin.toManagedSettings ublockDefaults
    ))
    (assertEq "ublock scalar settings use userSettings" "true" ublockUserSettings.prefetchingDisabled)
    (assertEq "ublock cosmetic setting keeps uBO key" "true" ublockUserSettings.parseAllABPHideFilters)
    (assertEq "ublock accent enables custom accent" "true" ublockUserSettings.uiAccentCustom)
    (assertEq "ublock large media keeps largeMediaSize in userSettings" "50"
      ublockUserSettings.largeMediaSize
    )
    (assertEq "ublock large media writes the global hostname switch"
      "no-large-media: behind-the-scene false\nno-large-media: * true"
      (builtins.fromJSON ublockManaged.adminSettings).hostnameSwitchesString
    )
    (assertEq "ublock per-site switches stay out of userSettings" true (
      lib.all (key: !(builtins.hasAttr key ublockSwitchUserSettings)) [
        "noCSPReports"
        "noCosmeticFiltering"
        "noLargeMedia"
        "noRemoteFonts"
        "noScripting"
      ]
    ))
    (assertEq "ublock per-site switches merge into hostnameSwitchesString"
      "no-large-media: behind-the-scene false\nno-scripting: example.com true\nno-csp-reports: * true\nno-cosmetic-filtering: * false\nno-large-media: * true\nno-remote-fonts: * true\nno-scripting: * false"
      ublockSwitchAdmin.hostnameSwitchesString
    )
    (assertEq "ublock typed large media stays in userSettings" "256"
      ublockSwitchUserSettings.largeMediaSize
    )
    (assertEq "ublock false per-site switches emit explicit false"
      "no-csp-reports: * false\nno-cosmetic-filtering: * false\nno-remote-fonts: * false\nno-scripting: * false"
      ublockAllFalseAdmin.hostnameSwitchesString
    )
    (assertEq "ublock empty hostnameSwitches clears user lines" ""
      (builtins.fromJSON ublockClearSwitches.adminSettings).hostnameSwitchesString
    )
    (assertEq "ublock empty hostnameSwitches keeps generated switch lines" "no-scripting: * true"
      (builtins.fromJSON ublockClearWithTypedSwitch.adminSettings).hostnameSwitchesString
    )
    (assertEq "ublock filter lists keep custom URLs and user filters" [
      "ublock-filters"
      "https://example.org/my-filter-list.txt"
      "user-filters"
    ] ublockManaged.toOverwrite.filterLists)
    (assertEq "ublock My filters use toOverwrite" [
      "||ads.example.org^"
    ] ublockManaged.toOverwrite.filters)
    (assertEq "ublock My rules use adminSettings" "example.com * * block"
      (builtins.fromJSON ublockManaged.adminSettings).dynamicFilteringString
    )
    (assertEq "ublock advanced settings use advancedSettings" [
      [
        "disableWebAssembly"
        "true"
      ]
    ] ublockManaged.advancedSettings)
    (assertEq "ublock disableDashboard is top-level" true ublockManaged.disableDashboard)
    (assertEq "ublock disabled popup parts are top-level" [
      "globalStats"
    ] ublockManaged.disabledPopupPanelParts)
    (assertEq "ublock trusted sites can be appended" [
      "example.net"
    ] ublockManaged.toAdd.trustedSiteDirectives)
  ];

  result = builtins.deepSeq checks true;
in
pkgs.runCommand "helium-lib-tests" { } ''
  echo ${lib.escapeShellArg (builtins.toJSON result)} > $out
''
