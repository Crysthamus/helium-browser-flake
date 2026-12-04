{
  lib,
  pkgs,
  self,
  ...
}:
let
  ublockId = "blockjmkbacgjkknlgpkjjiijinjdanf";
  sponsorBlockId = "mnjggcdmjocbbbhaepdhchncahnbgone";
  nativeHost = import ./native-host.nix {
    inherit pkgs lib;
    allowedOrigins = [ ublockId ];
  };

  commonNode =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    {
      imports = [ self.nixosModules.helium ];

      boot.loader.grub.enable = false;
      fileSystems."/" = {
        device = "/dev/vda1";
        fsType = "ext4";
      };
      system.stateVersion = "24.11";

      environment.systemPackages = [ pkgs.jq ];
      environment.etc."helium-prepare-profile" = lib.mkIf config.programs.helium.enable {
        source = config.programs.helium.finalPackage.passthru.prepareProfile;
      };
    };
in
pkgs.testers.nixosTest {
  name = "helium-nixos";

  nodes = {
    configured =
      { ... }:
      {
        imports = [ commonNode ];

        programs.helium = {
          enable = true;
          defaultBrowser = true;
          flags = [ "--enable-features=HeliumMiddleClickAutoscroll" ];
          nativeMessagingHosts = [ nativeHost.package ];
          settings = {
            appearance = {
              layout = "vertical";
              toolbar.showHome = true;
            };
            privacy = {
              network.secureConnections = "strict";
              thirdPartyCookies = "blockThirdParty";
            };
            autofill = {
              addresses = true;
              paymentMethods = false;
            };
            siteSettings.notifications = "block";
            performance.memorySaver = {
              enable = true;
              aggressiveness = "medium";
            };
            languages.preferred = [
              "en-US"
              "en"
            ];
            device.backgroundMode = true;
            privacy.heliumServices.crashReporting = "disabled";
          };
          preferences = {
            ntp.shortcust_visible = false;
            auto_pin_new_tab_groups = false;
            bookmark_bar.show_tab_groups = false;
            helium = {
              services.user_consented = true;
              browser = {
                layout = 2;
                mru_tab_cycling = true;
                show_avatar_button = false;
                rounded_frame = false;
                show_vertical_tabs_collapse_button = false;
              };
            };
          };
          extensions.sponsorBlock.id = sponsorBlockId;
          extensions.uBlockOrigin = {
            enable = true;
            pin = true;
            settings = {
              collapseBlocked = true;
              showIconBadge = false;
              contextMenuEnabled = true;
              cloudStorageEnabled = false;
              prefetchingDisabled = true;
              hyperlinkAuditingDisabled = true;
              noCSPReports = true;
              cnameUncloakEnabled = true;
              webrtcIPAddressHidden = false;
              uiTheme = "dark";
              accentColor = "#aca0f7";
              colorBlindFriendly = true;
              tooltipsDisabled = true;
              noCosmeticFiltering = true;
              largeMediaSize = 50;
              noRemoteFonts = true;
              noScripting = true;
              advancedUserEnabled = true;
              autoUpdate = false;
              suspendUntilListsAreLoaded = true;
              parseCosmeticFilters = true;
              ignoreGenericCosmeticFilters = true;
              filterLists = [
                "ublock-filters"
                "ublock-privacy"
                "https://example.org/my-filter-list.txt"
              ];
              filters = [ "||ads.example.org^" ];
              trustedSiteDirectives = [ "example.org" ];
              dynamicFilteringRules = [ "example.com * * block" ];
              urlFilteringRules = [ "||tracker.example^" ];
              hostnameSwitches = [ "no-scripting: example.com true" ];
              advancedSettings.disableWebAssembly = true;
              disableDashboard = true;
              disabledPopupPanelParts = [ "globalStats" ];
              additionalTrustedSiteDirectives = [ "example.net" ];
            };
          };
          profiles.work = {
            directory = "Work";
            name = "Work";
            avatar = "corgi";
            settings = {
              appearance = {
                layout = "compact";
                theme.mode = "light";
              };
            };
          };
          profiles.custom = {
            directory = "Custom";
            name = "Custom";
            avatar = ./nixos.nix;
          };
          extraPolicies.RestoreOnStartup = 1;
        };
      };

    minimal =
      { ... }:
      {
        imports = [ commonNode ];

        programs.helium.enable = true;
      };

    ublockOff =
      { ... }:
      {
        imports = [ commonNode ];

        programs.helium = {
          enable = true;
          extensions.uBlockOrigin = {
            enable = false;
            pin = false;
          };
        };
      };

    disabled =
      { ... }:
      {
        imports = [ commonNode ];

        programs.helium.enable = false;
      };
  };

  testScript = ''
    configured.wait_for_unit("multi-user.target")
    minimal.wait_for_unit("multi-user.target")
    disabled.wait_for_unit("multi-user.target")
    ublockOff.wait_for_unit("multi-user.target")

    configured.succeed("/etc/helium-prepare-profile")
    configured.succeed("helium --version")
    configured.succeed("test \"$(stat -c %a /root/.config/net.imput.helium/Default)\" = 700")
    configured.succeed("test \"$(stat -c %a /root/.config/net.imput.helium/Default/Preferences)\" = 600")
    configured.succeed("test \"$(stat -c %a '/root/.config/net.imput.helium/Local State')\" = 600")
    configured.succeed("jq -e '.extensions.pinned_extensions == [\"${ublockId}\"]' /root/.config/net.imput.helium/Default/Preferences")
    configured.succeed("grep -q -- '--enable-features=HeliumMiddleClickAutoscroll' $(command -v helium)")
    configured.succeed(
      "jq -e '.helium.browser.layout == 2 and .ntp.shortcust_visible == false' "
      "/root/.config/net.imput.helium/Default/Preferences"
    )
    configured.succeed(
      "jq -e '.browser.show_home_button == true and .https_only_mode_enabled == true and .intl.accept_languages == \"en-US,en\"' "
      "/root/.config/net.imput.helium/Default/Preferences"
    )
    configured.succeed(
      "jq -e '.profile.default_content_setting_values.notifications == 2 and .profile.cookie_controls_mode == 1 and .autofill.profile_enabled == true and .autofill.credit_card_enabled == false' "
      "/root/.config/net.imput.helium/Default/Preferences"
    )
    configured.succeed(
      "jq -e '.background_mode.enabled == true and .performance_tuning.high_efficiency_mode.state == 2 and .performance_tuning.high_efficiency_mode.aggressiveness == 1 and .helium.crash_reporting.mode == -1' "
      "'/root/.config/net.imput.helium/Local State'"
    )
    configured.succeed(
      "jq -e '.helium.browser.layout == 1 and .browser.theme.color_scheme2 == 1' "
      "/root/.config/net.imput.helium/Work/Preferences"
    )
    configured.succeed(
      "jq -e '.profile.info_cache.Work.name == \"Work\" and .profile.info_cache.Work.avatar_icon == \"chrome://theme/IDR_PROFILE_AVATAR_28\" and .profile.info_cache.Work.use_gaia_picture == false and .profile.info_cache.Work.is_using_default_name == false' "
      "'/root/.config/net.imput.helium/Local State'"
    )
    configured.succeed(
      "jq -e '.profile.info_cache.Custom.name == \"Custom\" and .profile.info_cache.Custom.use_gaia_picture == true and .profile.info_cache.Custom.gaia_picture_file_name == \"Custom Avatar Picture.png\" and .profile.info_cache.Custom.is_using_default_name == false' "
      "'/root/.config/net.imput.helium/Local State'"
    )
    configured.succeed("test -f '/root/.config/net.imput.helium/Custom/Custom Avatar Picture.png'")
    configured.succeed("test -f /etc/chromium/policies/managed/helium.json")
    configured.succeed("test -f /etc/chromium/native-messaging-hosts/${nativeHost.name}.json")
    configured.succeed("grep -q '${nativeHost.name}' /etc/chromium/native-messaging-hosts/${nativeHost.name}.json")
    configured.succeed(
      "jq -e '.ExtensionInstallForcelist == [\"${sponsorBlockId}\"]' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.ExtensionSettings[\"${sponsorBlockId}\"].installation_mode == null and .ExtensionSettings[\"${sponsorBlockId}\"].update_url == null and .ExtensionSettings[\"${sponsorBlockId}\"].toolbar_pin == \"default_unpinned\"' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.ExtensionSettings[\"${ublockId}\"].installation_mode == null' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.ExtensionSettings[\"${ublockId}\"].update_url == null' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.ExtensionSettings[\"${ublockId}\"].toolbar_pin == \"force_pinned\"' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].toOverwrite.filterLists == [\"ublock-filters\", \"ublock-privacy\", \"https://example.org/my-filter-list.txt\", \"user-filters\"]' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].toOverwrite.filters == [\"||ads.example.org^\"]' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].toOverwrite.trustedSiteDirectives == [\"example.org\"]' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].userSettings | map({ key: .[0], value: .[1] }) | from_entries | .prefetchingDisabled == \"true\" and .uiTheme == \"dark\" and .parseAllABPHideFilters == \"true\" and .largeMediaSize == \"50\" and .uiAccentCustom == \"true\" and .uiAccentCustom0 == \"#aca0f7\"' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].userSettings | map(.[0]) | (index(\"noCSPReports\") == null and index(\"noCosmeticFiltering\") == null and index(\"noLargeMedia\") == null and index(\"noRemoteFonts\") == null and index(\"noScripting\") == null)' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].adminSettings | fromjson | .dynamicFilteringString == \"example.com * * block\" and .urlFilteringString == \"||tracker.example^\" and .hostnameSwitchesString == \"no-large-media: behind-the-scene false\\nno-scripting: example.com true\\nno-csp-reports: * true\\nno-cosmetic-filtering: * true\\nno-large-media: * true\\nno-remote-fonts: * true\\nno-scripting: * true\"' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].advancedSettings | map({ key: .[0], value: .[1] }) | from_entries | .disableWebAssembly == \"true\"' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].disableDashboard == true and .\"3rdparty\".extensions[\"${ublockId}\"].disabledPopupPanelParts == [\"globalStats\"]' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.\"3rdparty\".extensions[\"${ublockId}\"].toAdd.trustedSiteDirectives == [\"example.net\"]' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed(
      "jq -e '.RestoreOnStartup == 1' "
      "/etc/chromium/policies/managed/helium.json"
    )
    configured.succeed("grep -q 'text/html=helium.desktop' /etc/xdg/mimeapps.list")
    configured.succeed("grep -q 'BROWSER=\"helium\"' /etc/set-environment")

    minimal.succeed("helium --version")
    minimal.succeed("test ! -e /etc/chromium/policies/managed/helium.json")

    ublockOff.succeed("/etc/helium-prepare-profile")
    ublockOff.succeed("helium --version")
    ublockOff.succeed(
      "jq -e '.extensions.settings[\"${ublockId}\"].disable_reasons == [1]' "
      "/root/.config/net.imput.helium/Default/Preferences"
    )
    ublockOff.succeed(
      "jq -e '(.extensions.pinned_extensions // []) | index(\"${ublockId}\") == null' "
      "/root/.config/net.imput.helium/Default/Preferences"
    )

    disabled.succeed("test ! -e /etc/chromium/policies/managed/helium.json")
    disabled.succeed("test ! -e /run/current-system/sw/bin/helium")
  '';
}
