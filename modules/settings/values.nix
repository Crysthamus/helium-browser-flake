{ lib }:
let
  inherit (lib) concatMapAttrs concatStringsSep optionalAttrs;

  settingsOptions = import ./options.nix { inherit lib; };
  inherit (settingsOptions) shortcutCommands toolbarActions;

  enumValue = mapping: value: if value == null then null else mapping.${value};

  prefGroup = prefix: values: concatMapAttrs (name: value: pref "${prefix}.${name}" value) values;

  joinOrNull = separator: values: if values == null then null else concatStringsSep separator values;

  pref = name: value: optionalAttrs (value != null) { ${name} = value; };

  layoutValues = {
    classic = 0;
    compact = 1;
    vertical = 2;
    dynamic = 3;
  };

  themeModeValues = {
    system = 0;
    light = 1;
    dark = 2;
  };

  thirdPartyCookiesValues = {
    allow = 0;
    blockThirdParty = 1;
    blockIncognito = 2;
  };

  contentSettingValues = {
    default = 0;
    allow = 1;
    block = 2;
    ask = 3;
  };

  secureConnectionsValues = {
    off = {
      https_only_mode_enabled = false;
      https_first_balanced_mode_enabled = false;
    };
    balanced = {
      https_only_mode_enabled = false;
      https_first_balanced_mode_enabled = true;
    };
    strict = {
      https_only_mode_enabled = true;
      https_first_balanced_mode_enabled = false;
    };
  };

  restoreOnStartupValues = {
    newTab = 5;
    continue = 1;
    urls = 4;
  };

  preloadPagesValues = {
    standard = 0;
    disabled = 2;
    extended = 3;
  };

  memorySaverAggressivenessValues = {
    conservative = 0;
    medium = 1;
    aggressive = 2;
  };

  themeSystemValues = {
    classic = 0;
    gtk = 1;
    qt = 2;
  };

  crashReportingValues = {
    disabled = -1;
    ask = 0;
    automatic = 1;
  };

  interfaceDensityValues = {
    default = 0;
    spacious = 1;
  };

  hexDigits = {
    "0" = 0;
    "1" = 1;
    "2" = 2;
    "3" = 3;
    "4" = 4;
    "5" = 5;
    "6" = 6;
    "7" = 7;
    "8" = 8;
    "9" = 9;
    "a" = 10;
    "b" = 11;
    "c" = 12;
    "d" = 13;
    "e" = 14;
    "f" = 15;
  };

  hexToArgb =
    value:
    if builtins.match "#[0-9a-fA-F]{6}" value == null then
      null
    else
      let
        digits = lib.stringToCharacters (lib.removePrefix "#" value);
        rgb = lib.foldl' (acc: digit: acc * 16 + hexDigits.${lib.toLower digit}) 0 digits;
      in
      4278190080 + rgb;

  signedArgb = argb: if argb > 2147483647 then argb - 4294967296 else argb;

  themePreferences =
    theme:
    let
      accent = theme.grayscale != null || theme.color != null;
      grayscale = if theme.color != null then false else theme.grayscale;
      userColor =
        if theme.color != null then
          signedArgb (hexToArgb theme.color)
        else if theme.grayscale != null then
          0
        else
          null;
      themeId =
        if theme.color != null then
          "user_color_theme_id"
        else if theme.grayscale != null then
          ""
        else
          null;
    in
    pref "browser.theme.user_color2" userColor
    // pref "browser.theme.is_grayscale2" grayscale
    // pref "browser.theme.color_variant2" (if accent then 0 else null)
    // pref "extensions.theme.id" themeId
    // pref "extensions.theme.system_theme" (enumValue themeSystemValues theme.systemTheme);

  mkValues =
    settings:
    let
      inherit (settings)
        accessibility
        appearance
        autofill
        behavior
        device
        downloads
        keyboardShortcuts
        languages
        performance
        privacy
        search
        siteSettings
        ;

      toolbarPinnedActions =
        let
          names = builtins.attrNames toolbarActions;
          managed = lib.any (name: appearance.toolbar.${name} != null) names;
          enabled = lib.mapAttrsToList (_: action: action.id) (
            lib.filterAttrs (name: _: appearance.toolbar.${name} == true) toolbarActions
          );
        in
        if managed then enabled else null;

      shortcutOverrides =
        lib.mapAttrs' (name: value: lib.nameValuePair (toString shortcutCommands.${name}.id) value)
          (lib.filterAttrs (_: value: value.added != [ ] || value.removed != [ ]) keyboardShortcuts.commands);

      customAccelerators = shortcutOverrides // keyboardShortcuts.custom;

      fontFamilyPreferences =
        concatMapAttrs (family: value: pref "webkit.webprefs.fonts.${family}.Zyyy" value)
          {
            standard = appearance.fonts.standardFont;
            serif = appearance.fonts.serifFont;
            sansserif = appearance.fonts.sansSerifFont;
            fixed = appearance.fonts.fixedWidthFont;
            math = appearance.fonts.mathFont;
          };

      appearancePreferences =
        pref "helium.browser.layout" (enumValue layoutValues appearance.layout)
        // pref "helium.browser.centered_location_bar" appearance.centeredAddressBar
        // pref "helium.browser.minimal_location_bar" appearance.minimalAddressBar
        // pref "helium.browser.show_progress_bar" appearance.showProgressBar
        // pref "helium.browser.rounded_frame" appearance.roundedFrame
        // pref "helium.browser.zen_mode" appearance.frameless.enable
        // pref "helium.browser.zen_mode_sidebar_pinned" appearance.frameless.sidebarPinned
        // pref "helium.browser.zen_mode_top_chrome_pinned" appearance.frameless.topChromePinned
        // pref "helium.browser.vertical_right_aligned" appearance.verticalTabs.onRight
        // pref "vertical_tabs.expand_on_hover" appearance.verticalTabs.expandOnHover
        // pref "helium.settings.behavior.vertical_collapse_shortcut" appearance.verticalTabs.collapseShortcut
        // pref "helium.browser.show_vertical_tabs_collapse_button" (
          if appearance.toolbar.showCollapseTabs != null then
            appearance.toolbar.showCollapseTabs
          else
            appearance.verticalTabs.showCollapseButton
        )
        // pref "helium.browser.native_frame_materials" appearance.window.nativeMaterials
        // pref "helium.browser.show_zoom_indicator" appearance.showZoomIndicator
        // pref "helium.browser.show_back_button" appearance.toolbar.showBack
        // pref "helium.browser.show_reload_button" appearance.toolbar.showReload
        // pref "helium.browser.show_avatar_button" appearance.toolbar.showAvatar
        // pref "helium.browser.show_extensions_button" appearance.toolbar.showExtensions
        // pref "helium.browser.show_menu_button" appearance.toolbar.showMenu
        // pref "helium.browser.show_media_button" appearance.toolbar.showMediaControls
        // pref "helium.browser.show_dynamic_new_tab_button" appearance.toolbar.showNewTab
        // pref "browser.show_home_button" appearance.toolbar.showHome
        // pref "browser.show_forward_button" appearance.toolbar.showForward
        // pref "browser.pin_split_tab_button" appearance.toolbar.showSplitView
        // pref "toolbar.pinned_actions" toolbarPinnedActions
        // pref "browser.custom_chrome_frame" (
          if appearance.window.systemTitleBar == null then null else !appearance.window.systemTitleBar
        )
        // pref "homepage_is_newtabpage" (
          if appearance.homeButton.page == null then null else appearance.homeButton.page == "newTab"
        )
        // pref "homepage" appearance.homeButton.url
        // pref "bookmark_bar.show_on_all_tabs" (
          if appearance.bookmarksBar == null then null else appearance.bookmarksBar == "always"
        )
        // pref "bookmark_bar.show_tab_groups" appearance.showTabGroupsInBookmarkBar
        // pref "side_panel.is_right_aligned" appearance.sidePanelOnRight
        // pref "webkit.webprefs.default_font_size" appearance.fonts.defaultSize
        // pref "webkit.webprefs.minimum_font_size" appearance.fonts.minimumSize
        // pref "webkit.webprefs.default_fixed_font_size" appearance.fonts.fixedWidthSize
        // fontFamilyPreferences
        // pref "browser.theme.color_scheme2" (enumValue themeModeValues appearance.theme.mode)
        // themePreferences appearance.theme
        // pref "partition.default_zoom_level" appearance.pageZoom;

      behaviorPreferences =
        pref "session.restore_on_startup" (enumValue restoreOnStartupValues behavior.startup)
        // pref "session.startup_urls" behavior.startupUrls
        // pref "helium.browser.new_tab_next_to_active" behavior.openNewTabsNextToActive
        // pref "helium.browser.mru_tab_cycling" behavior.mruTabCycling
        // pref "helium.browser.shift_right_click_context_menu" behavior.shiftRightClickContextMenu
        // pref "helium.settings.a11y.copy_page_url_shortcut" behavior.copyPageUrlShortcut
        // pref "auto_pin_new_tab_groups" behavior.autoPinNewTabGroups
        // pref "browser.split_view_drag_and_drop_enabled" behavior.splitViewDragAndDrop;

      privacyPreferences =
        pref "helium.noise.enabled" privacy.fingerprintingProtection
        // pref "profile.cookie_controls_mode" (enumValue thirdPartyCookiesValues privacy.thirdPartyCookies)
        // optionalAttrs (
          privacy.network.secureConnections != null
        ) secureConnectionsValues.${privacy.network.secureConnections}
        // pref "helium.global_privacy_control" privacy.security.globalPrivacyControl
        // pref "enable_do_not_track" privacy.security.doNotTrack;

      heliumServicesPreferences =
        pref "helium.services.enabled" privacy.heliumServices.enable
        // pref "helium.services.ext_proxy" privacy.heliumServices.proxyExtensionDownloads
        // pref "helium.services.bangs" privacy.heliumServices.bangs
        // pref "helium.services.spellcheck_files" privacy.heliumServices.dictionaryDownloads
        // pref "helium.services.browser_updates" privacy.heliumServices.componentUpdates
        // pref "helium.services.ublock_assets" privacy.heliumServices.ublockFilterLists
        // pref "helium.services.web_push" privacy.heliumServices.webPush
        // pref "helium.services.push_server" privacy.heliumServices.pushServer
        // pref "helium.services.origin_override" privacy.heliumServices.originOverride
        // pref "helium.services.disable_schema_alerts" privacy.heliumServices.disableSchemaAlerts;

      autofillPreferences =
        pref "autofill.profile_enabled" autofill.addresses
        // pref "autofill.credit_card_enabled" autofill.paymentMethods;

      siteSettingsPreferences =
        let
          contentSetting =
            name: value:
            pref "profile.default_content_setting_values.${name}" (enumValue contentSettingValues value);
        in
        contentSetting "notifications" siteSettings.notifications
        // contentSetting "geolocation" siteSettings.geolocation
        // contentSetting "media_stream_camera" siteSettings.camera
        // contentSetting "media_stream_mic" siteSettings.microphone
        // contentSetting "javascript" siteSettings.javascript
        // contentSetting "images" siteSettings.images
        // contentSetting "popups" siteSettings.popups
        // contentSetting "automatic_downloads" siteSettings.automaticDownloads
        // contentSetting "clipboard" siteSettings.clipboard
        // contentSetting "automatic_fullscreen" siteSettings.automaticFullscreen
        // contentSetting "sound" siteSettings.sound;

      performancePreferences =
        pref "performance_tuning.tab_discarding.exceptions" performance.alwaysKeepActiveSites
        // pref "performance_tuning.tab_discarding.exceptions_with_time" (
          if performance.alwaysKeepActiveSites == null then
            null
          else
            builtins.listToAttrs (
              map (site: {
                name = site;
                value = "0";
              }) performance.alwaysKeepActiveSites
            )
        )
        // pref "net.network_prediction_options" (enumValue preloadPagesValues performance.preloadPages)
        // pref "cpu_performance_tier_override" performance.cpuPerformanceTierOverride;

      searchPreferences =
        pref "search.suggest_enabled" search.suggestions
        // pref "helium.omnibox.autocomplete.history_enabled" search.historySuggestions
        // pref "helium.omnibox.autocomplete.bookmark_enabled" search.bookmarkSuggestions;

      languagePreferences =
        pref "intl.selected_languages" (joinOrNull "," languages.preferred)
        // pref "intl.accept_languages" (joinOrNull "," languages.preferred)
        // pref "browser.enable_spellchecking" languages.spellCheck.enable
        // pref "spellcheck.dictionaries" languages.spellCheck.dictionaries;

      downloadPreferences =
        pref "download.default_directory" downloads.directory
        // pref "download.prompt_for_download" downloads.promptForDownload
        // pref "download_bubble.partial_view_enabled" downloads.showWhenDone;

      captionPreferences = prefGroup "accessibility.captions" {
        live_caption_enabled = accessibility.captions.enable;
        live_caption_language = accessibility.captions.language;
        live_caption_mask_offensive_words = accessibility.captions.maskOffensiveWords;
        text_size = accessibility.captions.textSize;
        text_font = accessibility.captions.textFont;
        text_color = accessibility.captions.textColor;
        text_opacity = accessibility.captions.textOpacity;
        background_color = accessibility.captions.backgroundColor;
        background_opacity = accessibility.captions.backgroundOpacity;
        text_shadow = accessibility.captions.textShadow;
      };

      accessibilityPreferences =
        pref "settings.a11y.focus_highlight" accessibility.focusHighlight
        // pref "settings.a11y.caretbrowsing.enabled" accessibility.caretBrowsing
        // pref "webkit.webprefs.tabs_to_links" accessibility.tabsToLinks
        // captionPreferences;

      keyboardShortcutPreferences =
        pref "omnibox.prevent_url_elisions" keyboardShortcuts.alwaysShowFullUrls
        // pref "helium.browser.custom_accelerators" (
          if customAccelerators == { } then null else customAccelerators
        );

      deviceLocalState =
        pref "background_mode.enabled" device.backgroundMode
        // pref "hardware_acceleration_mode.enabled" device.hardwareAcceleration;

      appearanceLocalState =
        pref "browser.hovercard.image_previews_enabled" appearance.tabHoverCard.showImages
        // pref "browser.hovercard.memory_usage_enabled" appearance.tabHoverCard.showMemoryUsage;

      privacyLocalState =
        pref "dns_over_https.mode" privacy.network.secureDns.mode
        // pref "dns_over_https.templates" (joinOrNull " " privacy.network.secureDns.templates);

      performanceLocalState =
        pref "performance_tuning.intervention_notification.enabled" performance.performanceIssueAlerts
        // pref "performance_tuning.discard_ring_treatment.enabled" performance.differentiateHibernatedTabs
        // pref "performance_tuning.high_efficiency_mode.state" (
          if performance.memorySaver.enable == null then
            null
          else if performance.memorySaver.enable then
            2
          else
            0
        )
        // pref "performance_tuning.high_efficiency_mode.aggressiveness" (
          enumValue memorySaverAggressivenessValues performance.memorySaver.aggressiveness
        );

      heliumServicesLocalState = pref "helium.crash_reporting.mode" (
        enumValue crashReportingValues privacy.heliumServices.crashReporting
      );

      accessibilityLocalState =
        pref "helium.browser.ui_density" (enumValue interfaceDensityValues accessibility.interfaceDensity)
        // pref "settings.a11y.overscroll_history_navigation" accessibility.overscrollHistoryNavigation
        // pref "settings.toast.alert_level" (
          if accessibility.copyConfirmation == null then
            null
          else if accessibility.copyConfirmation then
            0
          else
            1
        );
    in
    {
      inherit (languages.spellCheck) customWords;

      preferences =
        appearancePreferences
        // behaviorPreferences
        // privacyPreferences
        // heliumServicesPreferences
        // autofillPreferences
        // siteSettingsPreferences
        // performancePreferences
        // searchPreferences
        // languagePreferences
        // downloadPreferences
        // accessibilityPreferences
        // keyboardShortcutPreferences;

      localState =
        appearanceLocalState
        // deviceLocalState
        // privacyLocalState
        // performanceLocalState
        // heliumServicesLocalState
        // accessibilityLocalState;
    };
in
{
  inherit mkValues;
}
