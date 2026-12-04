{ lib }:
let
  inherit (lib)
    concatLists
    concatStringsSep
    mkOption
    optional
    optionalAttrs
    types
    unique
    ;

  boolString = value: if value then "true" else "false";

  settingValue = value: if builtins.isBool value then boolString value else toString value;

  settingPair =
    name: value:
    optional (value != null) [
      name
      (settingValue value)
    ];

  perSiteSwitchLine = name: value: optional (value != null) "${name}: * ${boolString value}";

  perSiteSwitchLines =
    settings:
    concatLists [
      (perSiteSwitchLine "no-csp-reports" settings.noCSPReports)
      (perSiteSwitchLine "no-cosmetic-filtering" settings.noCosmeticFiltering)
      (optional (settings.largeMediaSize != null) "no-large-media: * true")
      (perSiteSwitchLine "no-remote-fonts" settings.noRemoteFonts)
      (perSiteSwitchLine "no-scripting" settings.noScripting)
    ];

  hostnameSwitchesString =
    settings:
    let
      typed = perSiteSwitchLines settings;
      existing = settings.hostnameSwitches;
      lines =
        optional (settings.largeMediaSize != null) "no-large-media: behind-the-scene false"
        ++ (if existing == null then [ ] else existing)
        ++ typed;
    in
    if existing == null && typed == [ ] then null else concatStringsSep "\n" lines;

  helpers = import ../option-helpers.nix { inherit lib; };
  inherit (helpers)
    nullableBool
    nullableStrings
    strings
    ;

  toOverwrite =
    settings:
    optionalAttrs (settings.filterLists != [ ]) {
      filterLists = unique (
        settings.filterLists
        ++ optional (settings.filters != null && settings.filters != [ ]) "user-filters"
      );
    }
    // optionalAttrs (settings.filters != null) {
      inherit (settings) filters;
    }
    // optionalAttrs (settings.trustedSiteDirectives != [ ]) {
      inherit (settings) trustedSiteDirectives;
    };

  adminSettings =
    settings:
    let
      switches = hostnameSwitchesString settings;
    in
    optionalAttrs (settings.dynamicFilteringRules != null) {
      dynamicFilteringString = concatStringsSep "\n" settings.dynamicFilteringRules;
    }
    // optionalAttrs (settings.urlFilteringRules != null) {
      urlFilteringString = concatStringsSep "\n" settings.urlFilteringRules;
    }
    // optionalAttrs (switches != null) {
      hostnameSwitchesString = switches;
    };
in
{
  id = "blockjmkbacgjkknlgpkjjiijinjdanf";
  install = false;

  settingsOptions = {
    collapseBlocked = nullableBool "Collapse placeholders left by blocked elements. `null` leaves uBO's default.";
    showIconBadge = nullableBool "Show the number of blocked requests on the toolbar icon. `null` leaves uBO's default.";
    contextMenuEnabled = nullableBool "Let uBO add entries to the browser context menu. `null` leaves uBO's default.";
    cloudStorageEnabled = nullableBool "Enable uBO's browser-sync cloud storage support. `null` leaves uBO's default.";
    prefetchingDisabled = nullableBool "Disable browser prefetching. `null` leaves uBO's default.";
    hyperlinkAuditingDisabled = nullableBool "Disable hyperlink auditing. `null` leaves uBO's default.";
    noCSPReports = nullableBool "Block CSP reports through uBO's global `no-csp-reports` hostname switch. `null` omits the switch; `false` writes an explicit `false`.";
    cnameUncloakEnabled = nullableBool "Uncloak canonical names. `null` leaves uBO's default.";
    webrtcIPAddressHidden = nullableBool "Hide the local IP address from WebRTC. `null` leaves uBO's default.";

    uiTheme = mkOption {
      type = types.nullOr (
        types.enum [
          "auto"
          "light"
          "dark"
        ]
      );
      default = null;
      description = "uBO dashboard theme. `null` leaves uBO's default.";
    };

    accentColor = mkOption {
      type = types.nullOr (
        types.addCheck types.str (value: builtins.match "#[0-9a-fA-F]{6}" value != null)
      );
      default = null;
      description = "Custom uBO accent color as a six-digit hex string, for example `#aca0f7`. Setting it enables `uiAccentCustom`. `null` leaves uBO's default.";
    };

    colorBlindFriendly = nullableBool "Use uBO's color-blind-friendly colors. `null` leaves uBO's default.";
    tooltipsDisabled = nullableBool "Disable uBO tooltips. `null` leaves uBO's default.";
    noCosmeticFiltering = nullableBool "Disable cosmetic filtering through uBO's global `no-cosmetic-filtering` hostname switch. `null` omits the switch; `false` writes an explicit `false`.";

    largeMediaSize = mkOption {
      type = types.nullOr (types.addCheck types.int (value: value >= 0));
      default = null;
      description = "Block media elements larger than this many KB by default. Writes `largeMediaSize` and uBO's global `no-large-media` hostname switch; `null` leaves uBO's default.";
    };

    noRemoteFonts = nullableBool "Block remote fonts through uBO's global `no-remote-fonts` hostname switch. `null` omits the switch; `false` writes an explicit `false`.";
    noScripting = nullableBool "Disable JavaScript through uBO's global `no-scripting` hostname switch. `null` omits the switch; `false` writes an explicit `false`.";
    advancedUserEnabled = nullableBool "Enable advanced-user features and dynamic filtering. `null` leaves uBO's default.";
    autoUpdate = nullableBool "Automatically update filter lists. `null` leaves uBO's default.";
    suspendUntilListsAreLoaded = nullableBool "Suspend network activity until all filter lists are loaded. `null` leaves uBO's default.";
    parseCosmeticFilters = nullableBool "Parse and enforce cosmetic filters. Maps to uBO's `parseAllABPHideFilters`. `null` leaves uBO's default.";
    ignoreGenericCosmeticFilters = nullableBool "Ignore generic cosmetic filters. `null` leaves uBO's default.";

    filterLists = strings "Filter-list tokens or URLs to select. A non-empty list replaces uBO's selected set; `[]` leaves it unchanged. Dashboard group headings are not tokens; list each child token explicitly. `filters` adds `user-filters` automatically.";
    filters = nullableStrings "Lines for the My filters pane. `null` leaves the pane unchanged; `[]` clears it.";
    trustedSiteDirectives = strings "Trusted-site directives. A non-empty list replaces the local trusted sites; `[]` leaves them unchanged.";
    dynamicFilteringRules = nullableStrings "Permanent dynamic filtering rules for the My rules pane. `null` leaves them unchanged; `[]` clears them.";
    urlFilteringRules = nullableStrings "Permanent static extended filtering rules for the My rules pane. `null` leaves them unchanged; `[]` clears them.";
    hostnameSwitches = nullableStrings "Permanent hostname switches for the My rules pane. `null` leaves them unchanged; `[]` clears them. Typed per-site switch options are appended after this list.";

    advancedSettings = mkOption {
      type = types.attrsOf (
        types.oneOf [
          types.bool
          types.int
          types.str
        ]
      );
      default = { };
      description = "Hidden uBO advanced settings as name/value pairs. Use sparingly; these are not the dashboard toggles.";
    };
    disableDashboard = nullableBool "Prevent access to uBO's dashboard. `null` leaves uBO's default.";
    disabledPopupPanelParts = mkOption {
      type = types.listOf (
        types.enum [
          "globalStats"
          "basicTools"
          "extraTools"
          "overviewPane"
        ]
      );
      default = [ ];
      description = "Popup-panel parts to remove. `[]` leaves the popup unchanged.";
    };
    additionalTrustedSiteDirectives = strings "Trusted-site directives to append instead of replacing the local list. `[]` adds nothing.";
  };

  toManagedSettings =
    settings:
    let
      userSettings = concatLists [
        (settingPair "collapseBlocked" settings.collapseBlocked)
        (settingPair "showIconBadge" settings.showIconBadge)
        (settingPair "contextMenuEnabled" settings.contextMenuEnabled)
        (settingPair "cloudStorageEnabled" settings.cloudStorageEnabled)
        (settingPair "prefetchingDisabled" settings.prefetchingDisabled)
        (settingPair "hyperlinkAuditingDisabled" settings.hyperlinkAuditingDisabled)
        (settingPair "cnameUncloakEnabled" settings.cnameUncloakEnabled)
        (settingPair "webrtcIPAddressHidden" settings.webrtcIPAddressHidden)
        (settingPair "uiTheme" settings.uiTheme)
        (settingPair "colorBlindFriendly" settings.colorBlindFriendly)
        (settingPair "tooltipsDisabled" settings.tooltipsDisabled)
        (settingPair "advancedUserEnabled" settings.advancedUserEnabled)
        (settingPair "autoUpdate" settings.autoUpdate)
        (settingPair "suspendUntilListsAreLoaded" settings.suspendUntilListsAreLoaded)
        (settingPair "parseAllABPHideFilters" settings.parseCosmeticFilters)
        (settingPair "ignoreGenericCosmeticFilters" settings.ignoreGenericCosmeticFilters)
        (settingPair "uiAccentCustom" (if settings.accentColor == null then null else true))
        (settingPair "uiAccentCustom0" settings.accentColor)
        (settingPair "largeMediaSize" settings.largeMediaSize)
      ];
      advanced = lib.mapAttrsToList (name: value: [
        name
        (settingValue value)
      ]) settings.advancedSettings;
      overwrite = toOverwrite settings;
      admin = adminSettings settings;
    in
    optionalAttrs (settings.disableDashboard != null) {
      inherit (settings) disableDashboard;
    }
    // optionalAttrs (settings.disabledPopupPanelParts != [ ]) {
      inherit (settings) disabledPopupPanelParts;
    }
    // optionalAttrs (settings.additionalTrustedSiteDirectives != [ ]) {
      toAdd = {
        trustedSiteDirectives = settings.additionalTrustedSiteDirectives;
      };
    }
    // optionalAttrs (userSettings != [ ]) { inherit userSettings; }
    // optionalAttrs (advanced != [ ]) { advancedSettings = advanced; }
    // optionalAttrs (overwrite != { }) { toOverwrite = overwrite; }
    // optionalAttrs (admin != { }) { adminSettings = builtins.toJSON admin; };
}
