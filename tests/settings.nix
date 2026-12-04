{
  pkgs,
  lib,
}:
let
  evaluate =
    settings:
    (lib.evalModules {
      modules = [
        ../modules/settings
        { programs.helium.settings = settings; }
      ];
    }).config.programs.helium;

  configured = evaluate {
    appearance = {
      layout = "vertical";
      centeredAddressBar = true;
      minimalAddressBar = true;
      showProgressBar = true;
      roundedFrame = true;
      frameless = {
        enable = false;
        sidebarPinned = true;
        topChromePinned = true;
      };
      verticalTabs = {
        onRight = true;
        expandOnHover = true;
        collapseShortcut = true;
        showCollapseButton = true;
      };
      window = {
        nativeMaterials = true;
        systemTitleBar = false;
      };
      showZoomIndicator = true;
      sidePanelOnRight = true;
      bookmarksBar = "always";
      showTabGroupsInBookmarkBar = true;
      toolbar = {
        showBack = true;
        showForward = true;
        showReload = true;
        showHome = true;
        showSplitView = true;
        showCollapseTabs = true;
        showNewTab = true;
        showExtensions = true;
        showMediaControls = true;
        showAvatar = true;
        showMenu = true;
      };
      homeButton = {
        page = "url";
        url = "https://example.org";
      };
      tabHoverCard = {
        showImages = true;
        showMemoryUsage = true;
      };
      fonts = {
        defaultSize = 18;
        minimumSize = 10;
        fixedWidthSize = 14;
        standardFont = "Fira Sans";
        serifFont = "Noto Serif";
        sansSerifFont = "Noto Sans";
        fixedWidthFont = "Fira Code";
        mathFont = "Noto Sans Math";
      };
      theme = {
        mode = "dark";
        color = "#7aa2f7";
        systemTheme = "gtk";
      };
      pageZoom = 1.1;
    };
    behavior = {
      startup = "urls";
      startupUrls = [ "https://example.com" ];
      openNewTabsNextToActive = true;
      mruTabCycling = true;
      shiftRightClickContextMenu = true;
      copyPageUrlShortcut = true;
      autoPinNewTabGroups = true;
      splitViewDragAndDrop = true;
    };
    privacy = {
      fingerprintingProtection = true;
      thirdPartyCookies = "blockThirdParty";
      network = {
        secureConnections = "strict";
        secureDns = {
          mode = "secure";
          templates = [
            "https://dns.example/dns-query"
            "https://dns2.example/dns-query"
          ];
        };
      };
      security = {
        globalPrivacyControl = true;
        doNotTrack = true;
      };
      heliumServices = {
        enable = false;
        proxyExtensionDownloads = true;
        bangs = false;
        dictionaryDownloads = true;
        componentUpdates = false;
        ublockFilterLists = true;
        webPush = true;
        pushServer = "wss://push.example";
        originOverride = "https://services.example";
        disableSchemaAlerts = true;
        crashReporting = "disabled";
      };
    };
    autofill = {
      addresses = true;
      paymentMethods = true;
    };
    siteSettings = {
      notifications = "block";
      geolocation = "allow";
      camera = "block";
      microphone = "ask";
      javascript = "allow";
      images = "block";
      popups = "block";
      automaticDownloads = "allow";
      clipboard = "ask";
      automaticFullscreen = "block";
      sound = "allow";
    };
    performance = {
      performanceIssueAlerts = true;
      differentiateHibernatedTabs = true;
      alwaysKeepActiveSites = [ "https://example.com" ];
      memorySaver = {
        enable = true;
        aggressiveness = "aggressive";
      };
      preloadPages = "extended";
      cpuPerformanceTierOverride = 3;
    };
    search = {
      suggestions = true;
      historySuggestions = true;
      bookmarkSuggestions = true;
    };
    languages = {
      preferred = [
        "en-US"
        "en"
      ];
      spellCheck = {
        enable = true;
        dictionaries = [ "en-US" ];
        customWords = [ "Nix" ];
      };
    };
    downloads = {
      directory = "/tmp/downloads";
      promptForDownload = true;
      showWhenDone = true;
    };
    accessibility = {
      interfaceDensity = "spacious";
      focusHighlight = true;
      caretBrowsing = true;
      tabsToLinks = true;
      overscrollHistoryNavigation = true;
      copyConfirmation = true;
      captions = {
        enable = true;
        language = "en-US";
        maskOffensiveWords = true;
        textSize = "125%";
        textFont = "Arial";
        textColor = "255,255,255";
        textOpacity = 90;
        backgroundColor = "0,0,0";
        backgroundOpacity = 100;
        textShadow = "0 0 1px black";
      };
    };
    device = {
      backgroundMode = true;
      hardwareAcceleration = false;
    };
    keyboardShortcuts = {
      alwaysShowFullUrls = true;
      commands.back.added = [ "Alt+ArrowLeft" ];
      custom."34071" = {
        added = [ "Control+Shift+KeyC" ];
        removed = [ "Control+KeyC" ];
      };
    };
  };

  defaults = evaluate { };

  integerZoom = evaluate { appearance.pageZoom = 2; };

  grayscaleTheme = evaluate { appearance.theme.grayscale = true; };

  accentWithGrayscaleOff = evaluate {
    appearance.theme = {
      color = "#000000";
      grayscale = false;
    };
  };

  toolbarMapped = evaluate {
    appearance.verticalTabs.showCollapseButton = true;
    appearance.toolbar = {
      showSplitView = true;
      showCollapseTabs = false;
      showTabSearch = true;
      showBookmarks = true;
      showDownloads = false;
    };
  };

  allToolbarActions = evaluate {
    appearance.toolbar = lib.genAttrs (builtins.attrNames (import ../modules/settings/keybindings.nix)
      .toolbarActions) (_: true);
  };

  allToolbarActionCount = builtins.length (
    builtins.attrNames (import ../modules/settings/keybindings.nix).toolbarActions
  );

  keybindingMapped = evaluate {
    keyboardShortcuts.commands = {
      back.added = [ "Alt+ArrowLeft" ];
      tabSearch.removed = [ "Control+Shift+KeyA" ];
    };
  };

  allKeybindings = evaluate {
    keyboardShortcuts.commands = lib.mapAttrs (_: _: {
      added = [ "Control+KeyZ" ];
    }) (import ../modules/settings/keybindings.nix).shortcutCommands;
  };

  allKeybindingCount = builtins.length (
    builtins.attrNames (import ../modules/settings/keybindings.nix).shortcutCommands
  );

  invalidCpuTier = builtins.tryEval (
    builtins.deepSeq (evaluate { performance.cpuPerformanceTierOverride = -1; }).settingsPreferences
      true
  );

  invalidOpacity = builtins.tryEval (
    builtins.deepSeq (evaluate { accessibility.captions.textOpacity = 101; }).settingsPreferences true
  );

  expectedPreferences = {
    "helium.browser.layout" = 2;
    "helium.browser.centered_location_bar" = true;
    "helium.browser.minimal_location_bar" = true;
    "helium.browser.show_progress_bar" = true;
    "helium.browser.rounded_frame" = true;
    "helium.browser.zen_mode" = false;
    "helium.browser.zen_mode_sidebar_pinned" = true;
    "helium.browser.zen_mode_top_chrome_pinned" = true;
    "helium.browser.vertical_right_aligned" = true;
    "vertical_tabs.expand_on_hover" = true;
    "helium.browser.native_frame_materials" = true;
    "helium.browser.show_zoom_indicator" = true;
    "helium.browser.show_back_button" = true;
    "browser.show_forward_button" = true;
    "helium.browser.show_reload_button" = true;
    "browser.show_home_button" = true;
    "browser.pin_split_tab_button" = true;
    "helium.browser.show_dynamic_new_tab_button" = true;
    "helium.browser.show_vertical_tabs_collapse_button" = true;
    "helium.browser.show_extensions_button" = true;
    "helium.browser.show_media_button" = true;
    "helium.browser.show_avatar_button" = true;
    "helium.browser.show_menu_button" = true;
    "browser.custom_chrome_frame" = true;
    "homepage_is_newtabpage" = false;
    "homepage" = "https://example.org";
    "bookmark_bar.show_on_all_tabs" = true;
    "bookmark_bar.show_tab_groups" = true;
    "side_panel.is_right_aligned" = true;
    "webkit.webprefs.default_font_size" = 18;
    "webkit.webprefs.minimum_font_size" = 10;
    "webkit.webprefs.default_fixed_font_size" = 14;
    "webkit.webprefs.fonts.standard.Zyyy" = "Fira Sans";
    "webkit.webprefs.fonts.serif.Zyyy" = "Noto Serif";
    "webkit.webprefs.fonts.sansserif.Zyyy" = "Noto Sans";
    "webkit.webprefs.fonts.fixed.Zyyy" = "Fira Code";
    "webkit.webprefs.fonts.math.Zyyy" = "Noto Sans Math";
    "browser.theme.color_scheme2" = 2;
    "browser.theme.user_color2" = -8740105;
    "browser.theme.is_grayscale2" = false;
    "browser.theme.color_variant2" = 0;
    "extensions.theme.id" = "user_color_theme_id";
    "extensions.theme.system_theme" = 1;
    "partition.default_zoom_level" = 1.1;
    "session.restore_on_startup" = 4;
    "session.startup_urls" = [ "https://example.com" ];
    "helium.browser.new_tab_next_to_active" = true;
    "helium.browser.mru_tab_cycling" = true;
    "helium.browser.shift_right_click_context_menu" = true;
    "helium.settings.a11y.copy_page_url_shortcut" = true;
    "helium.settings.behavior.vertical_collapse_shortcut" = true;
    "auto_pin_new_tab_groups" = true;
    "browser.split_view_drag_and_drop_enabled" = true;
    "helium.noise.enabled" = true;
    "profile.cookie_controls_mode" = 1;
    "https_only_mode_enabled" = true;
    "https_first_balanced_mode_enabled" = false;
    "helium.global_privacy_control" = true;
    "enable_do_not_track" = true;
    "helium.services.enabled" = false;
    "helium.services.ext_proxy" = true;
    "helium.services.bangs" = false;
    "helium.services.spellcheck_files" = true;
    "helium.services.browser_updates" = false;
    "helium.services.ublock_assets" = true;
    "helium.services.web_push" = true;
    "helium.services.push_server" = "wss://push.example";
    "helium.services.origin_override" = "https://services.example";
    "helium.services.disable_schema_alerts" = true;
    "performance_tuning.tab_discarding.exceptions" = [ "https://example.com" ];
    "performance_tuning.tab_discarding.exceptions_with_time" = {
      "https://example.com" = "0";
    };
    "net.network_prediction_options" = 3;
    "cpu_performance_tier_override" = 3;
    "autofill.profile_enabled" = true;
    "autofill.credit_card_enabled" = true;
    "profile.default_content_setting_values.notifications" = 2;
    "profile.default_content_setting_values.geolocation" = 1;
    "profile.default_content_setting_values.media_stream_camera" = 2;
    "profile.default_content_setting_values.media_stream_mic" = 3;
    "profile.default_content_setting_values.javascript" = 1;
    "profile.default_content_setting_values.images" = 2;
    "profile.default_content_setting_values.popups" = 2;
    "profile.default_content_setting_values.automatic_downloads" = 1;
    "profile.default_content_setting_values.clipboard" = 3;
    "profile.default_content_setting_values.automatic_fullscreen" = 2;
    "profile.default_content_setting_values.sound" = 1;
    "search.suggest_enabled" = true;
    "helium.omnibox.autocomplete.history_enabled" = true;
    "helium.omnibox.autocomplete.bookmark_enabled" = true;
    "intl.selected_languages" = "en-US,en";
    "intl.accept_languages" = "en-US,en";
    "browser.enable_spellchecking" = true;
    "spellcheck.dictionaries" = [ "en-US" ];
    "download.default_directory" = "/tmp/downloads";
    "download.prompt_for_download" = true;
    "download_bubble.partial_view_enabled" = true;
    "settings.a11y.focus_highlight" = true;
    "settings.a11y.caretbrowsing.enabled" = true;
    "webkit.webprefs.tabs_to_links" = true;
    "accessibility.captions.live_caption_enabled" = true;
    "accessibility.captions.live_caption_language" = "en-US";
    "accessibility.captions.live_caption_mask_offensive_words" = true;
    "accessibility.captions.text_size" = "125%";
    "accessibility.captions.text_font" = "Arial";
    "accessibility.captions.text_color" = "255,255,255";
    "accessibility.captions.text_opacity" = 90;
    "accessibility.captions.background_color" = "0,0,0";
    "accessibility.captions.background_opacity" = 100;
    "accessibility.captions.text_shadow" = "0 0 1px black";
    "omnibox.prevent_url_elisions" = true;
    "helium.browser.custom_accelerators" = {
      "33000" = {
        added = [ "Alt+ArrowLeft" ];
        removed = [ ];
      };
      "34071" = {
        added = [ "Control+Shift+KeyC" ];
        removed = [ "Control+KeyC" ];
      };
    };
  };

  expectedLocalState = {
    "helium.browser.ui_density" = 1;
    "browser.hovercard.image_previews_enabled" = true;
    "browser.hovercard.memory_usage_enabled" = true;
    "background_mode.enabled" = true;
    "hardware_acceleration_mode.enabled" = false;
    "dns_over_https.mode" = "secure";
    "dns_over_https.templates" = "https://dns.example/dns-query https://dns2.example/dns-query";
    "performance_tuning.intervention_notification.enabled" = true;
    "performance_tuning.discard_ring_treatment.enabled" = true;
    "performance_tuning.high_efficiency_mode.state" = 2;
    "performance_tuning.high_efficiency_mode.aggressiveness" = 2;
    "helium.crash_reporting.mode" = -1;
    "settings.a11y.overscroll_history_navigation" = true;
    "settings.toast.alert_level" = 0;
  };

  inherit (import ./assert.nix { prefix = "helium settings"; }) assertEq;

  checks = [
    (assertEq "preferences" expectedPreferences configured.settingsPreferences)
    (assertEq "Local State" expectedLocalState configured.settingsLocalState)
    (assertEq "integer page zoom" 2 integerZoom.settingsPreferences."partition.default_zoom_level")
    (assertEq "grayscale clears the accent color" {
      "browser.theme.user_color2" = 0;
      "browser.theme.is_grayscale2" = true;
      "browser.theme.color_variant2" = 0;
      "extensions.theme.id" = "";
    } grayscaleTheme.settingsPreferences)
    (assertEq "accent color wins over grayscale = false" {
      "browser.theme.user_color2" = -16777216;
      "browser.theme.is_grayscale2" = false;
      "browser.theme.color_variant2" = 0;
      "extensions.theme.id" = "user_color_theme_id";
    } accentWithGrayscaleOff.settingsPreferences)
    (assertEq "toolbar action mapping" {
      "browser.pin_split_tab_button" = true;
      "helium.browser.show_vertical_tabs_collapse_button" = false;
      "toolbar.pinned_actions" = [
        "kActionSidePanelShowBookmarks"
        "kActionTabSearch"
      ];
    } toolbarMapped.settingsPreferences)
    (assertEq "all toolbar actions are mapped" allToolbarActionCount (
      builtins.length allToolbarActions.settingsPreferences."toolbar.pinned_actions"
    ))
    (assertEq "typed keyboard commands" {
      "helium.browser.custom_accelerators" = {
        "33000" = {
          added = [ "Alt+ArrowLeft" ];
          removed = [ ];
        };
        "52500" = {
          added = [ ];
          removed = [ "Control+Shift+KeyA" ];
        };
      };
    } keybindingMapped.settingsPreferences)
    (assertEq "all keybinding commands are mapped" allKeybindingCount (
      builtins.length (
        builtins.attrNames allKeybindings.settingsPreferences."helium.browser.custom_accelerators"
      )
    ))
    (assertEq "out-of-range CPU tier is rejected" false invalidCpuTier.success)
    (assertEq "out-of-range caption opacity is rejected" false invalidOpacity.success)
    (assertEq "default preferences" { } defaults.settingsPreferences)
    (assertEq "default Local State" { } defaults.settingsLocalState)
  ];

  result = builtins.deepSeq checks true;
in
pkgs.runCommand "helium-settings-tests" { } ''
  echo ${lib.escapeShellArg (builtins.toJSON result)} > $out
''
