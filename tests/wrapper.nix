{
  pkgs,
  lib,
  ...
}:
let
  fakePackage = pkgs.runCommand "helium-fake-package" { } ''
    mkdir -p $out/bin
    printf '#!/bin/sh\necho helium\n' > $out/bin/helium
    chmod +x $out/bin/helium
  '';

  configured =
    args:
    import ../modules/wrapper.nix (
      {
        inherit pkgs lib;
        package = fakePackage;
        manageProfile = true;
      }
      // args
    );

  ublockId = "blockjmkbacgjkknlgpkjjiijinjdanf";

  first = configured {
    preferences = {
      helium.browser.layout = 2;
      helium.browser.always_keep_active = [ "example.org" ];
      helium.browser.fresh = "value";
    };
  };

  second = configured {
    preferences.helium.browser.rounded_frame = false;
  };

  third = configured {
    localState.hardware_acceleration_mode.enabled = true;
  };

  empty = configured { };

  simplePreferences = configured {
    preferences.helium.browser.layout = 2;
  };

  withCustomWords = configured {
    customWords = [
      "nixword"
      "shared"
    ];
  };

  changedCustomWords = configured {
    customWords = [ "nixword" ];
  };

  clearedCustomWords = configured { customWords = [ ]; };

  profileCustomWords = configured {
    customWords = [ "globalword" ];
    profiles = [
      {
        directory = "Work";
        avatarFile = null;
        preferences = { };
        customWords = [ "workword" ];
      }
    ];
  };

  withoutCustomWords = configured { };

  pinFalseProfile = configured {
    profiles = [
      {
        directory = "Work";
        avatarFile = null;
        preferences = { };
        customWords = null;
      }
    ];
    unpinExtensions = [ ublockId ];
  };

  pinTrueProfile = configured {
    profiles = [
      {
        directory = "Work";
        avatarFile = null;
        preferences = { };
        customWords = null;
      }
    ];
    pinExtensions = [ ublockId ];
  };

  permissions = configured {
    preferences.helium.browser.layout = 2;
    localState.hardware_acceleration_mode.enabled = true;
    customWords = [ "permword" ];
    profiles = [
      {
        directory = "Perm";
        avatarFile = null;
        preferences = { };
        customWords = [ "profileword" ];
      }
    ];
  };

  invalidDictionary = configured {
    customWords = [ "managed" ];
  };

  emptyObjectOne = configured {
    preferences = {
      empty = { };
      nested.value = 1;
    };
  };

  emptyObjectTwo = configured {
    preferences.nested = { };
  };

  emptyObjectCleared = configured { };
in
pkgs.runCommand "helium-wrapper-tests"
  {
    nativeBuildInputs = [
      pkgs.jq
      pkgs.coreutils
    ];
  }
  ''
      export HOME="$TMPDIR/home"
      stat_cmd=${lib.escapeShellArg "${pkgs.coreutils}/bin/stat"}
      env_cmd=${lib.escapeShellArg "${pkgs.coreutils}/bin/env"}
      mkdir -p "$HOME/.config/net.imput.helium/Default"
      preferences="$HOME/.config/net.imput.helium/Default/Preferences"
      printf '{"keep":1,"helium":{"browser":{"layout":1,"rounded_frame":true}}}\n' > "$preferences"

      ${first.passthru.prepareProfile}

      jq -e '.keep == 1' "$preferences"
      jq -e '.helium.browser.layout == 2' "$preferences"
      jq -e '.helium.browser.always_keep_active == [ "example.org" ]' "$preferences"
      jq -e '.helium.browser.fresh == "value"' "$preferences"

      ${second.passthru.prepareProfile}

      jq -e '.helium.browser.layout == 1' "$preferences"
      jq -e '.helium.browser.rounded_frame == false' "$preferences"
      jq -e '.helium.browser.always_keep_active == null' "$preferences"
      jq -e '.helium.browser.fresh == null' "$preferences"
      jq -e '.keep == 1' "$preferences"

      ${third.passthru.prepareProfile}

      jq -e '.helium.browser.rounded_frame == true' "$preferences"
      jq -e '.helium.browser.layout == 1' "$preferences"
      jq -e '.hardware_acceleration_mode.enabled == true' "$HOME/.config/net.imput.helium/Local State"

      [ ! -e "$preferences.helium-managed.json" ]

      ${empty.passthru.prepareProfile}

      jq -e '.hardware_acceleration_mode.enabled == null' "$HOME/.config/net.imput.helium/Local State"
      [ ! -e "$HOME/.config/net.imput.helium/Local State.helium-managed.json" ]

      ${emptyObjectOne.passthru.prepareProfile}

      jq -e '.empty == {} and .nested.value == 1 and .keep == 1' "$preferences"

      ${emptyObjectTwo.passthru.prepareProfile}

      jq -e '.empty == null and .nested == {} and .keep == 1' "$preferences"

      ${emptyObjectCleared.passthru.prepareProfile}

      jq -e '.nested == null and .keep == 1' "$preferences"

      dictionary="$HOME/.config/net.imput.helium/Default/Custom Dictionary.txt"
      printf 'userword\n' > "$dictionary"
      printf 'checksum_v1 = %s' "$(md5sum "$dictionary" | cut -d' ' -f1)" >> "$dictionary"

      ${withCustomWords.passthru.prepareProfile}

      dictionary_words="$TMPDIR/dictionary-words"
      dictionary_expected="$TMPDIR/dictionary-expected"
      awk '!/^checksum_v1 = /' "$dictionary" > "$dictionary_words"
      [ "$(sed -n 's/^checksum_v1 = //p' "$dictionary")" = "$(md5sum "$dictionary_words" | cut -d' ' -f1)" ]
      printf 'nixword\nshared\nuserword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"
      jq -e '.words == [ "nixword", "shared" ]' "$dictionary.helium-managed.json"

      awk '!/^checksum_v1 = /' "$dictionary.backup" > "$dictionary_words"
      printf 'userword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"

      ${changedCustomWords.passthru.prepareProfile}

      awk '!/^checksum_v1 = /' "$dictionary" > "$dictionary_words"
      [ "$(sed -n 's/^checksum_v1 = //p' "$dictionary")" = "$(md5sum "$dictionary_words" | cut -d' ' -f1)" ]
      printf 'nixword\nuserword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"

      awk '!/^checksum_v1 = /' "$dictionary.backup" > "$dictionary_words"
      printf 'nixword\nshared\nuserword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"

      ${clearedCustomWords.passthru.prepareProfile}

      awk '!/^checksum_v1 = /' "$dictionary" > "$dictionary_words"
      [ "$(sed -n 's/^checksum_v1 = //p' "$dictionary")" = "$(md5sum "$dictionary_words" | cut -d' ' -f1)" ]
      printf 'userword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"
      [ ! -e "$dictionary.helium-managed.json" ]

      ${profileCustomWords.passthru.prepareProfile}

      awk '!/^checksum_v1 = /' "$dictionary" > "$dictionary_words"
      printf 'globalword\nuserword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"

      profile_dictionary="$HOME/.config/net.imput.helium/Work/Custom Dictionary.txt"
      awk '!/^checksum_v1 = /' "$profile_dictionary" > "$dictionary_words"
      [ "$(sed -n 's/^checksum_v1 = //p' "$profile_dictionary")" = "$(md5sum "$dictionary_words" | cut -d' ' -f1)" ]
      printf 'workword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"
      jq -e '.words == [ "workword" ]' "$profile_dictionary.helium-managed.json"

      ${withoutCustomWords.passthru.prepareProfile}

      awk '!/^checksum_v1 = /' "$dictionary" > "$dictionary_words"
      printf 'globalword\nuserword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"
      jq -e '.words == [ "globalword" ]' "$dictionary.helium-managed.json"

      ${clearedCustomWords.passthru.prepareProfile}

      awk '!/^checksum_v1 = /' "$dictionary" > "$dictionary_words"
      printf 'userword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"
      [ ! -e "$dictionary.helium-managed.json" ]

      ${profileCustomWords.passthru.prepareProfile} --profile-directory=Work/

      awk '!/^checksum_v1 = /' "$profile_dictionary" > "$dictionary_words"
      printf 'workword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"

      invalid_home="$TMPDIR/invalid-dictionary"
      invalid_root="$invalid_home/config/net.imput.helium"
      invalid_dir="$invalid_root/Default"
      invalid_dictionary="$invalid_dir/Custom Dictionary.txt"
      mkdir -p "$invalid_dir"
      printf 'corruptword\nchecksum_v1 = deadbeef' > "$invalid_dictionary"
      printf 'backupword\n' > "$TMPDIR/dictionary-backup-body"
      cp "$TMPDIR/dictionary-backup-body" "$invalid_dictionary.backup"
      printf 'checksum_v1 = %s' "$(md5sum "$invalid_dictionary.backup" | cut -d' ' -f1)" >> "$invalid_dictionary.backup"

      "$env_cmd" HOME="$invalid_home" XDG_CONFIG_HOME="$invalid_home/config" ${invalidDictionary.passthru.prepareProfile}

      grep -q corruptword "$invalid_dictionary.invalid"
      awk '!/^checksum_v1 = /' "$invalid_dictionary" > "$dictionary_words"
      [ "$(sed -n 's/^checksum_v1 = //p' "$invalid_dictionary")" = "$(md5sum "$dictionary_words" | cut -d' ' -f1)" ]
      printf 'backupword\nmanaged\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"
      awk '!/^checksum_v1 = /' "$invalid_dictionary.backup" > "$dictionary_words"
      printf 'backupword\n' > "$dictionary_expected"
      diff -u "$dictionary_expected" "$dictionary_words"

      permissions_home="$TMPDIR/permissions"
      permissions_root="$permissions_home/config/net.imput.helium"
      "$env_cmd" HOME="$permissions_home" XDG_CONFIG_HOME="$permissions_home/config" ${permissions.passthru.prepareProfile}

      [ "$("$stat_cmd" -c %a "$permissions_root/Default")" = 700 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Default/Preferences")" = 600 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Default/Preferences.helium-managed.json")" = 600 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Default/Custom Dictionary.txt")" = 600 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Default/Custom Dictionary.txt.helium-managed.json")" = 600 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Perm")" = 700 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Perm/Custom Dictionary.txt")" = 600 ]
      [ "$("$stat_cmd" -c %a "$permissions_root/Local State")" = 600 ]
      [ ! -e "$permissions_root/.helium-managed.lock" ]

      wrapper_lock_home="$TMPDIR/wrapper-lock"
    wrapper_lock_root="$wrapper_lock_home/config/net.imput.helium"
    wrapper_lock_preferences="$wrapper_lock_root/Default/Preferences"
    mkdir -p "$wrapper_lock_root/Default"
    printf '{"helium":{"browser":{"layout":1}}}\n' > "$wrapper_lock_preferences"
    mkdir "$wrapper_lock_root/.helium-managed.lock"
    printf '999999\n' > "$wrapper_lock_root/.helium-managed.lock/pid"

    "$env_cmd" HOME="$wrapper_lock_home" XDG_CONFIG_HOME="$wrapper_lock_home/config" ${simplePreferences.passthru.prepareProfile}

    jq -e '.helium.browser.layout == 2' "$wrapper_lock_preferences"
    [ ! -e "$wrapper_lock_root/.helium-managed.lock" ]

    pin_false_home="$TMPDIR/pin-false"
      pin_false_root="$pin_false_home/config/net.imput.helium"
      "$env_cmd" HOME="$pin_false_home" XDG_CONFIG_HOME="$pin_false_home/config" ${pinFalseProfile.passthru.prepareProfile} --profile-directory=Work

      [ -f "$pin_false_root/Work/Preferences" ]
      jq -e '.extensions.pinned_extensions == []' "$pin_false_root/Work/Preferences"
      [ "$("$stat_cmd" -c %a "$pin_false_root/Work")" = 700 ]
      [ "$("$stat_cmd" -c %a "$pin_false_root/Work/Preferences")" = 600 ]

      pin_true_home="$TMPDIR/pin-true"
      pin_true_root="$pin_true_home/config/net.imput.helium"
      "$env_cmd" HOME="$pin_true_home" XDG_CONFIG_HOME="$pin_true_home/config" ${pinTrueProfile.passthru.prepareProfile} --profile-directory=Work

      jq -e '.extensions.pinned_extensions == [ "${ublockId}" ]' "$pin_true_root/Work/Preferences"

      pin_toggle_home="$TMPDIR/pin-toggle"
      pin_toggle_root="$pin_toggle_home/config/net.imput.helium"
      mkdir -p "$pin_toggle_root/Work"
      printf '{"extensions":{"pinned_extensions":["other"]}}\n' > "$pin_toggle_root/Work/Preferences"

      "$env_cmd" HOME="$pin_toggle_home" XDG_CONFIG_HOME="$pin_toggle_home/config" ${pinFalseProfile.passthru.prepareProfile} --profile-directory=Work

      jq -e '.extensions.pinned_extensions == [ "other" ]' "$pin_toggle_root/Work/Preferences"

      "$env_cmd" HOME="$pin_toggle_home" XDG_CONFIG_HOME="$pin_toggle_home/config" ${pinTrueProfile.passthru.prepareProfile} --profile-directory=Work

      jq -e '.extensions.pinned_extensions == [ "other", "${ublockId}" ]' "$pin_toggle_root/Work/Preferences"

      invalid_preferences_home="$TMPDIR/invalid-preferences"
      invalid_preferences_root="$invalid_preferences_home/config/net.imput.helium"
      invalid_preferences="$invalid_preferences_root/Default/Preferences"
      mkdir -p "$invalid_preferences_root/Default"
      printf '{"broken":' > "$invalid_preferences"

      "$env_cmd" HOME="$invalid_preferences_home" XDG_CONFIG_HOME="$invalid_preferences_home/config" ${simplePreferences.passthru.prepareProfile}

      grep -q broken "$invalid_preferences.invalid"
      jq -e '.helium.browser.layout == 2' "$invalid_preferences"

      recovery_home="$TMPDIR/recovery"
      recovery_root="$recovery_home/config/net.imput.helium"
      recovery_preferences="$recovery_root/Default/Preferences"
      mkdir -p "$recovery_root/Default"
      printf '{"keep":1,"helium":{"browser":{"layout":1}}}\n' > "$recovery_preferences"

      "$env_cmd" HOME="$recovery_home" XDG_CONFIG_HOME="$recovery_home/config" ${simplePreferences.passthru.prepareProfile}
      printf '{"broken":' > "$recovery_preferences"

      "$env_cmd" HOME="$recovery_home" XDG_CONFIG_HOME="$recovery_home/config" ${empty.passthru.prepareProfile}

      grep -q broken "$recovery_preferences.invalid"
      jq -e '.helium.browser.layout == 1' "$recovery_preferences"

      version_home="$TMPDIR/version"
      "$env_cmd" HOME="$version_home" XDG_CONFIG_HOME="$version_home/config" ${simplePreferences.passthru.prepareProfile} --version

      [ ! -e "$version_home/config/net.imput.helium" ]

      lock_home="$TMPDIR/lock"
      lock_root="$lock_home/config/net.imput.helium"
      lock_preferences="$lock_root/Default/Preferences"
      mkdir -p "$lock_root/Default"
      printf '{"helium":{"browser":{"layout":1}}}\n' > "$lock_preferences"
      ln -s "$(uname -n)-999999" "$lock_root/SingletonLock"
      touch "$lock_root/SingletonSocket" "$lock_root/SingletonCookie"

      "$env_cmd" HOME="$lock_home" XDG_CONFIG_HOME="$lock_home/config" ${simplePreferences.passthru.prepareProfile}

      jq -e '.helium.browser.layout == 2' "$lock_preferences"
      [ ! -e "$lock_root/SingletonLock" ]
      [ ! -e "$lock_root/SingletonSocket" ]
      [ ! -e "$lock_root/SingletonCookie" ]
      [ ! -e "$lock_root/.helium-managed.lock" ]

      live_lock_home="$TMPDIR/live-lock"
      live_lock_root="$live_lock_home/config/net.imput.helium"
      live_lock_preferences="$live_lock_root/Default/Preferences"
      mkdir -p "$live_lock_root/Default"
      printf '{"helium":{"browser":{"layout":1}}}\n' > "$live_lock_preferences"
      ln -s "$(uname -n)-$$" "$live_lock_root/SingletonLock"

      "$env_cmd" HOME="$live_lock_home" XDG_CONFIG_HOME="$live_lock_home/config" ${simplePreferences.passthru.prepareProfile}

      jq -e '.helium.browser.layout == 1' "$live_lock_preferences"
      [ -L "$live_lock_root/SingletonLock" ]

      if grep -q -- '--prefix' ${empty}/bin/helium; then
        echo "helium: the wrapper must not modify the browser PATH" >&2
        exit 1
      fi

      touch $out
  ''
