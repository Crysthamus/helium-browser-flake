{ lib }:
let
  inherit (lib)
    mkOption
    types
    ;

  helpers = import ../option-helpers.nix { inherit lib; };
  inherit (helpers)
    nullableBool
    nullableContentSetting
    nullableEnum
    nullableIntRange
    nullableNumber
    nullableString
    nullableStrings
    nullableUnsigned
    section
    ;

  keybindings = import ./keybindings.nix;
  inherit (keybindings) shortcutCommands toolbarActions;

  shortcutType = types.submodule {
    options = {
      added = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Accelerators added to the command, using `KeyboardEvent.code` names.";
      };
      removed = mkOption {
        type = types.listOf types.str;
        default = [ ];
        description = "Default accelerators removed from the command.";
      };
    };
  };

  shortcut =
    label:
    mkOption {
      type = shortcutType;
      default = { };
      description = ''
        Keyboard shortcut override for ${label}. `added` entries use
        `KeyboardEvent.code` names; `removed` entries remove default
        accelerators. Empty lists leave the command unchanged.
      '';
    };

  toolbarAction =
    action: nullableBool "Show the ${action.label} button through Chromium's pinned toolbar actions.";

  options = {
    appearance = section {
      layout = nullableEnum [ "classic" "compact" "vertical" "dynamic" ] ''
        Browser layout: `classic`, `compact`, `vertical`, or `dynamic`.
      '';
      centeredAddressBar = nullableBool "Center the address bar. Classic and Dynamic layouts.";
      minimalAddressBar = nullableBool "Show only the current site in the address bar until it is focused.";
      showProgressBar = nullableBool "Show page loading progress in the address bar.";
      roundedFrame = nullableBool "Draw a rounded frame around web contents.";
      frameless = section {
        enable = nullableBool "Hide the browser UI until the pointer reaches a window edge.";
        sidebarPinned = nullableBool "Keep the vertical tab strip visible while frameless mode is active.";
        topChromePinned = nullableBool "Keep the toolbar visible while frameless mode is active.";
      };

      verticalTabs = section {
        onRight = nullableBool "Place the vertical tab strip on the right side.";
        expandOnHover = nullableBool "Expand the vertical tab strip when the pointer hovers over it.";
        collapseShortcut = nullableBool "Use Ctrl+S to collapse the vertical tab strip.";
        showCollapseButton = nullableBool "Show the vertical tab strip collapse button.";
      };

      window = section {
        nativeMaterials = nullableBool "Use native window materials instead of opaque frame fills. macOS only; also requires Helium's experimental native-frame feature.";
        systemTitleBar = nullableBool "Use the Linux system title bar and window borders instead of Helium's custom frame. Linux only.";
      };

      showZoomIndicator = nullableBool "Show the zoom indicator in the address bar when zoom is not 100%.";
      sidePanelOnRight = nullableBool "Open the side panel on the right side.";
      bookmarksBar = nullableEnum [ "newTab" "always" ] ''
        Bookmarks bar visibility: `newTab` shows it only on the New Tab page,
        `always` shows it on every page. Hiding it everywhere is a policy
        (`BookmarksBarEnabled = false`), which is not a preference.
      '';
      showTabGroupsInBookmarkBar = nullableBool "Show saved tab groups in the bookmarks bar.";

      toolbar = section (
        {
          showBack = nullableBool "Show the Back button.";
          showForward = nullableBool "Show the Forward button when forward history exists.";
          showReload = nullableBool "Show the Reload button.";
          showHome = nullableBool "Show the Home button.";
          showSplitView = nullableBool "Show the Open in split view button.";
          showCollapseTabs = nullableBool ''
            Show the vertical-tab collapse button. This is the toolbar equivalent
            of `appearance.verticalTabs.showCollapseButton`; when set, it wins.
          '';
          showNewTab = nullableBool "Show the New Tab button. Dynamic layout only.";
          showExtensions = nullableBool "Show the extensions button.";
          showMediaControls = nullableBool "Show the media controls button while media is playing.";
          showAvatar = nullableBool "Show the profile avatar button.";
          showMenu = nullableBool "Show the main menu button.";
        }
        // lib.mapAttrs (name: action: toolbarAction action) toolbarActions
      );

      homeButton = section {
        page = nullableEnum [ "newTab" "url" ] ''
          Page opened by the Home button: the New Tab page or `homeButton.url`.
        '';
        url = nullableString "Home page URL, used when `homeButton.page = \"url\"`.";
      };

      tabHoverCard = section {
        showImages = nullableBool "Show page preview images in the tab hover card. Device-wide (Local State).";
        showMemoryUsage = nullableBool "Show each tab's memory usage in the tab hover card. Device-wide (Local State).";
      };

      fonts = section {
        defaultSize = nullableUnsigned "Default web page font size in pixels (Chromium's default is 16).";
        minimumSize = nullableUnsigned ''
          Minimum web page font size in pixels. Chromium's default is 0, which
          disables the minimum.
        '';
        fixedWidthSize = nullableUnsigned "Default fixed-width font size in pixels (Chromium's default is 13).";
        standardFont = nullableString ''
          Font family used when a page does not request a generic family.
          Chromium's global script setting; an empty string falls back to the
          browser default.
        '';
        serifFont = nullableString "Font family used for the `serif` generic family.";
        sansSerifFont = nullableString "Font family used for the `sans-serif` generic family.";
        fixedWidthFont = nullableString "Font family used for the `monospace` generic family.";
        mathFont = nullableString "Font family used for the `math` generic family.";
      };

      theme = section {
        mode = nullableEnum [ "system" "light" "dark" ] ''
          Browser color scheme. `system` follows the desktop appearance.
        '';
        color = nullableString ''
          Accent color as `#rrggbb`. Cannot be combined with `grayscale`.
          Replaces any selected theme extension. Removing it restores the
          previous theme.
        '';
        grayscale = nullableBool ''
          Use Helium's grayscale default theme. Cannot be combined with `color`.
          Replaces any selected theme extension. Removing it restores the
          previous theme.
        '';
        systemTheme = nullableEnum [ "classic" "gtk" "qt" ] ''
          Linux system theme used by the default theme: `classic` uses Helium's
          own colors, `gtk` and `qt` follow the desktop toolkit theme. Linux
          only; has no effect with a custom accent or grayscale theme.
        '';
      };

      pageZoom = nullableNumber ''
        Default page zoom factor for the profile, for example `1.1` for 110%.
      '';
    };

    behavior = section {
      startup = nullableEnum [ "newTab" "continue" "urls" ] ''
        What Helium opens on startup: the New Tab page, the previous session,
        or the URLs in `behavior.startupUrls`.
      '';
      startupUrls = nullableStrings "URLs opened on startup when `behavior.startup = \"urls\"`.";
      openNewTabsNextToActive = nullableBool "Open new tabs next to the active tab.";
      mruTabCycling = nullableBool "Cycle through tabs in most-recently-used order with Ctrl+Tab.";
      shiftRightClickContextMenu = nullableBool "Force the browser context menu with Shift+Right Click.";
      copyPageUrlShortcut = nullableBool "Enable quick page link copying with Ctrl+Shift+C.";
      autoPinNewTabGroups = nullableBool "Automatically pin new tab groups to the bookmarks bar.";
      splitViewDragAndDrop = nullableBool "Allow split view drag-and-drop from the left or right window edge.";
    };

    performance = section {
      performanceIssueAlerts = nullableBool "Show notifications that suggest ways to improve detected performance issues. Device-wide (Local State).";
      differentiateHibernatedTabs = nullableBool "Visually differentiate hibernated tabs. Device-wide (Local State).";
      alwaysKeepActiveSites = nullableStrings "URL patterns that are never hibernated or discarded by Memory Saver.";
      memorySaver = section {
        enable = nullableBool "Free memory from inactive tabs.";
        aggressiveness = nullableEnum [
          "conservative"
          "medium"
          "aggressive"
        ] "How aggressively inactive tabs are discarded.";
      };
      preloadPages = nullableEnum [ "disabled" "standard" "extended" ] "Page preloading mode.";
      cpuPerformanceTierOverride = nullableIntRange 0 4 ''
        Override the CPU performance tier reported to websites with a value
        from `0` to `4`. `null` leaves the current value untouched.
      '';
    };

    search = section {
      suggestions = nullableBool "Send address bar input to the default search engine for suggestions.";
      historySuggestions = nullableBool "Show browsing history in address bar suggestions.";
      bookmarkSuggestions = nullableBool "Show bookmarks in address bar suggestions.";
    };

    privacy = section {
      fingerprintingProtection = nullableBool "Add noise to fingerprintable browser features.";
      thirdPartyCookies =
        nullableEnum
          [
            "allow"
            "blockThirdParty"
            "blockIncognito"
          ]
          ''
            Third-party cookie controls. `allow` turns the legacy control off;
            `blockThirdParty` blocks third-party cookies everywhere;
            `blockIncognito` blocks them only in Incognito windows. Chromium
            features such as Tracking Protection may still restrict cookies.
          '';

      network = section {
        secureConnections = nullableEnum [ "off" "balanced" "strict" ] ''
          Always-use-secure-connections mode. `balanced` warns about insecure public
          sites; `strict` also warns about local network sites.
        '';
        secureDns = section {
          mode = nullableEnum [ "off" "automatic" "secure" ] "Secure DNS mode. Device-wide (Local State).";
          templates = nullableStrings ''
            Secure DNS provider templates. Device-wide (Local State). Used with
            `mode = "secure"` or `"automatic"`.
          '';
        };
      };

      security = section {
        globalPrivacyControl = nullableBool "Send the Global Privacy Control signal.";
        doNotTrack = nullableBool "Send a Do Not Track signal.";
      };

      heliumServices = section {
        enable = nullableBool "Allow connecting to Helium services.";
        proxyExtensionDownloads = nullableBool "Proxy extension downloads and updates through Helium services.";
        bangs = nullableBool "Allow downloading the !bangs list.";
        dictionaryDownloads = nullableBool "Allow downloading spell-check dictionary files.";
        componentUpdates = nullableBool ''
          Allow automatic browser and component updates. On Linux only component
          updates are fetched; the package manager handles browser updates.
        '';
        ublockFilterLists = nullableBool "Allow downloading uBlock Origin filter lists.";
        webPush = nullableBool "Allow receiving web push messages through Helium services.";
        pushServer = nullableString ''
          Custom WebSocket push server. Empty uses Helium's server. Accepts
          `wss://` URLs or `ws://` on localhost. Only used when `webPush` is on
          and Helium's web push feature is enabled.
        '';
        originOverride = nullableString ''
          Use a custom Helium services instance. HTTPS only.
        '';
        disableSchemaAlerts = nullableBool "Do not show notifications about Helium services changes.";
        crashReporting = nullableEnum [
          "disabled"
          "ask"
          "automatic"
        ] "Crash report handling. Stored in Local State.";
      };
    };

    autofill = section {
      addresses = nullableBool "Save and fill addresses.";
      paymentMethods = nullableBool "Save and fill payment methods.";
    };

    siteSettings = section {
      notifications = nullableContentSetting [
        "allow"
        "block"
        "ask"
      ] "Default notification permission for all sites.";
      geolocation = nullableContentSetting [
        "allow"
        "block"
        "ask"
      ] "Default location permission for all sites.";
      camera = nullableContentSetting [
        "allow"
        "block"
        "ask"
      ] "Default camera permission for all sites.";
      microphone = nullableContentSetting [
        "allow"
        "block"
        "ask"
      ] "Default microphone permission for all sites.";
      javascript = nullableContentSetting [
        "allow"
        "block"
      ] "Default JavaScript permission for all sites.";
      images = nullableContentSetting [ "allow" "block" ] "Default image permission for all sites.";
      popups = nullableContentSetting [ "allow" "block" ] "Default pop-up permission for all sites.";
      automaticDownloads = nullableContentSetting [
        "allow"
        "block"
        "ask"
      ] "Default automatic-download permission for all sites.";
      clipboard = nullableContentSetting [
        "allow"
        "block"
        "ask"
      ] "Default clipboard permission for all sites.";
      automaticFullscreen = nullableContentSetting [
        "allow"
        "block"
      ] "Default automatic-fullscreen permission for all sites.";
      sound = nullableContentSetting [
        "allow"
        "block"
      ] "Default sound playback permission for all sites.";
    };

    languages = section {
      preferred = nullableStrings "Preferred languages, in priority order, for example `[ \"en-US\" \"en\" ]`.";
      spellCheck = section {
        enable = nullableBool "Check spelling on web pages.";
        dictionaries = nullableStrings "Spell check dictionaries, for example `[ \"en-US\" ]`.";
        customWords = nullableStrings ''
          Words added to the profile's custom spell-check dictionary
          ("Customize spell check"). Listed words are managed: they are merged
          with words added in the browser and removed when they are no longer
          listed. `null` stops managing the dictionary; `[]` removes previously
          managed words. Each word must be non-empty, single-line, at most 99
          bytes, and have no leading or trailing whitespace. Requires the
          profile to be unlocked when Helium starts.
        '';
      };
    };

    downloads = section {
      directory = nullableString "Default download directory. Use an absolute path.";
      promptForDownload = nullableBool "Ask where to save each file before downloading.";
      showWhenDone = nullableBool "Show downloads when they are done.";
    };

    accessibility = section {
      interfaceDensity = nullableEnum [ "default" "spacious" ] ''
        Interface density. `default` is the compact layout; `spacious` adds
        padding in the toolbar and menus. Device-wide (Local State); changes
        apply after restarting Helium.
      '';
      focusHighlight = nullableBool "Show a quick highlight on the focused object.";
      caretBrowsing = nullableBool "Navigate pages with a text cursor (caret browsing).";
      tabsToLinks = nullableBool "Press Tab to move focus to links on a page. macOS only.";
      overscrollHistoryNavigation = nullableBool "Swipe between pages to navigate back and forward. Linux only; device-wide (Local State).";
      copyConfirmation = nullableBool ''
        Show a confirmation toast when copying links, images, or videos. When
        `false`, only toasts that require a response are shown. Device-wide
        (Local State).
      '';
      captions = section {
        enable = nullableBool "Enable Live Caption.";
        language = nullableString "Live Caption language code, for example `en-US`.";
        maskOffensiveWords = nullableBool "Mask offensive words in captions.";
        textSize = nullableString "Caption text size as a percentage, for example `100%`.";
        textFont = nullableString "Caption font family or font name.";
        textColor = nullableString "Caption text color as comma-separated RGB values, for example `255,255,255`.";
        textOpacity = nullableIntRange 0 100 "Caption text opacity from 0 to 100.";
        backgroundColor = nullableString "Caption background color as comma-separated RGB values.";
        backgroundOpacity = nullableIntRange 0 100 "Caption background opacity from 0 to 100.";
        textShadow = nullableString "CSS text shadow for captions.";
      };
    };

    device = section {
      backgroundMode = nullableBool "Continue running background apps when Helium is closed. Device-wide (Local State).";
      hardwareAcceleration = nullableBool "Use graphics acceleration when available. Device-wide (Local State).";
    };

    keyboardShortcuts = section {
      alwaysShowFullUrls = nullableBool "Always show full URLs in the address bar.";
      commands = section (lib.mapAttrs (name: command: shortcut command.label) shortcutCommands);
      custom = mkOption {
        type = types.attrsOf shortcutType;
        default = { };
        example = {
          "34071" = {
            added = [ "Control+Shift+KeyC" ];
            removed = [ ];
          };
        };
        description = ''
          Custom keyboard shortcuts, keyed by Chromium command ID such as
          `34071` for Copy URL. Each command lists accelerators to add and
          remove. Values use `KeyboardEvent.code` names such as
          `Control+Shift+KeyC`. Command IDs come from Chromium's
          `chrome_command_ids.h` and can change between releases. Removing an
          entry restores that command's default accelerators.
        '';
      };
    };
  };
in
{
  inherit shortcutCommands toolbarActions;
  type = types.submodule { inherit options; };
}
