{
  pkgs,
  lib,
  package,
  flags ? [ ],
  preferences ? { },
  localState ? { },
  customWords ? null,
  profiles ? [ ],
  unpinExtensions ? [ ],
  pinExtensions ? [ ],
  manageProfile ? false,
  isDarwin ? false,
}:
let
  hasFlags = flags != [ ];
  hasProfiles = profiles != [ ];
  hasPreferences = preferences != { };
  hasLocalState = localState != { };
  hasUnpin = unpinExtensions != [ ];
  hasPin = pinExtensions != [ ];
  hasCustomWords = customWords != null || lib.any (profile: profile.customWords != null) profiles;
  hasProfileSetup =
    hasProfiles
    || hasPreferences
    || hasLocalState
    || hasUnpin
    || hasPin
    || hasCustomWords
    || manageProfile;

  managedProfileCheck = lib.optionalString hasProfiles ''
    managed_profile=0
    for declared in ${
      lib.concatStringsSep " " (
        map (
          profile: lib.escapeShellArg (if isDarwin then lib.toLower profile.directory else profile.directory)
        ) profiles
      )
    }; do
      if [ "$profile_directory_key" = "$declared" ]; then
        managed_profile=1
      fi
    done
  '';

  activeProfileGuard = lib.optionalString hasProfiles ''
    if [ "$managed_profile" -eq 0 ]; then
  '';

  activeProfileGuardEnd = lib.optionalString hasProfiles ''
    fi
  '';

  preferencesFile = pkgs.writeText "helium-preferences.json" (builtins.toJSON preferences);
  localStateFile = pkgs.writeText "helium-local-state.json" (builtins.toJSON localState);

  customWordsFile =
    name: words:
    pkgs.writeText "helium-${name}-custom-words.txt" (lib.concatMapStrings (word: "${word}\n") words);

  profilePreferencesFile =
    profile:
    pkgs.writeText "helium-preferences-${profile.directory}.json" (builtins.toJSON profile.preferences);

  mergeProgram = pkgs.writeText "helium-managed-merge.jq" ''
    def leaves:
      . as $value
      | if ($value | type) == "object" then
          if ($value | length) == 0 then
            [ [ ] ]
          else
            [ $value | to_entries[] | .key as $key | (.value | leaves | .[] | [ $key ] + .) ]
          end
        else
          [ [ ] ]
        end;

    def leaf_paths:
      [ leaves[] | select(length > 0) ];

    def has_path($path):
      if ($path | length) == 0 then
        true
      else
        . as $node
        | $path[0] as $key
        | ($node | type) == "object"
          and ($node | has($key))
          and (($node[$key]) | has_path($path[1:]))
      end;

    def set_leaf($path; $value):
      if ($path | length) == 0 then
        $value
      else
        $path[0] as $key
        | (if type == "object" then . else { } end) as $parent
        | $parent
        | .[$key] = (($parent[$key] // null) | set_leaf($path[1:]; $value))
      end;

    def del_leaf($path):
      if ($path | length) == 0 then
        .
      else
        $path[0] as $key
        | if type == "object" and has($key) then
            if ($path | length) == 1 then
              del(.[$key])
            else
              .[$key] |= del_leaf($path[1:])
            end
          else
            .
          end
      end;

    $desired[0] as $wanted
    | ($state[0].managed // { }) as $managed
    | ($state[0].originals // { }) as $originals
    | ($wanted | leaf_paths) as $wanted_paths
    | ($managed | leaf_paths) as $managed_paths
    | ($originals | leaf_paths) as $original_paths
    | (reduce $managed_paths[] as $path (.;
        if ($wanted_paths | any(. == $path)) then
          .
        elif ($original_paths | any(. == $path)) then
          set_leaf($path; $originals | getpath($path))
        else
          del_leaf($path)
        end
      )) as $restored
    | (reduce $wanted_paths[] as $path ({ };
        if ($managed_paths | any(. == $path)) then
          if ($original_paths | any(. == $path)) then
            set_leaf($path; $originals | getpath($path))
          else
            .
          end
        elif
          ($restored | has_path($path))
          and (
            (($restored | getpath($path)) | type) != "object"
            or (($restored | getpath($path)) | length) > 0
          )
        then
          set_leaf($path; $restored | getpath($path))
        else
          .
        end
      )) as $next_originals
    | {
        file: (reduce $wanted_paths[] as $path ($restored;
          set_leaf($path; $wanted | getpath($path))
        )),
        state: {
          managed: $wanted,
          originals: $next_originals
        }
      }
  '';

  profileSections = lib.concatMapStrings (
    profile:
    let
      profileDir = lib.escapeShellArg profile.directory;
      preferencesPath = lib.escapeShellArg "${profilePreferencesFile profile}";
      customWordsPath = lib.escapeShellArg "${customWordsFile profile.directory (
        if profile.customWords == null then [ ] else profile.customWords
      )}";
    in
    ''
      profile_dir="$user_data_dir"/${profileDir}
      if mkdir -p "$profile_dir"; then
        merge_json "$profile_dir/Preferences" ${preferencesPath} ${
          if profile.preferences == { } then "1" else "0"
        }
        ${lib.optionalString (profile.avatarFile != null) ''
          if cp -f ${lib.escapeShellArg profile.avatarFile} "$profile_dir/Custom Avatar Picture.png"; then
            chmod u+w "$profile_dir/Custom Avatar Picture.png" 2>/dev/null || true
          else
            echo "helium: the avatar could not be copied to $profile_dir" >&2
          fi
        ''}
        ${lib.optionalString (profile.customWords != null) ''
          merge_dictionary "$profile_dir/Custom Dictionary.txt" ${customWordsPath} ${
            if profile.customWords == [ ] then "1" else "0"
          }
        ''}
        ${lib.optionalString hasPin ''pin_json "$profile_dir/Preferences"''}
        ${lib.optionalString hasUnpin ''unpin_json "$profile_dir/Preferences"''}
      else
        echo "helium: $profile_dir could not be created. skipping profile merge" >&2
      fi
    ''
  ) profiles;

  prepareProfile = pkgs.writeShellScript "helium-prepare-profile" ''
    set -u
    umask 077
    PATH=${lib.escapeShellArg (lib.makeBinPath [ pkgs.coreutils ])}:"$PATH"
    export PATH

    default_user_data_dir="${
      if isDarwin then
        "$HOME/Library/Application Support/net.imput.helium"
      else
        "\${XDG_CONFIG_HOME:-$HOME/.config}/net.imput.helium"
    }"
    user_data_dir="$default_user_data_dir"
    profile_directory="Default"

    for arg in "$@"; do
      case "$arg" in
        --version|--product-version|--help|-h)
          exit 0
          ;;
      esac
    done

    while [ "$#" -gt 0 ]; do
      case "$1" in
        --user-data-dir=*)
          user_data_dir="''${1#*=}"
          ;;
        --user-data-dir)
          shift
          if [ "$#" -gt 0 ]; then
            user_data_dir="$1"
          fi
          ;;
        --profile-directory=*)
          profile_directory="''${1#*=}"
          ;;
        --profile-directory)
          shift
          if [ "$#" -gt 0 ]; then
            profile_directory="$1"
          fi
          ;;
      esac
      shift
    done

    user_data_dir="''${user_data_dir:-$default_user_data_dir}"
    profile_directory="''${profile_directory:-Default}"

    normalize_profile_directory() {
      local value="$1"
      while [ "''${value%/}" != "$value" ]; do
        value="''${value%/}"
      done
      if [ -z "$value" ]; then
        value="Default"
      fi
      printf '%s' "$value"
    }

    profile_directory="$(normalize_profile_directory "$profile_directory")"
    profile_directory_key="$profile_directory"
    ${lib.optionalString isDarwin ''
      profile_directory_key="$(printf '%s' "$profile_directory" | ${pkgs.coreutils}/bin/tr '[:upper:]' '[:lower:]')"
    ''}

    if ! mkdir -p "$user_data_dir"; then
      echo "helium: could not create $user_data_dir. skipping settings merge" >&2
      exit 0
    fi

    # Stale-lock removal is best effort: a live process in another PID
    # namespace can look dead to kill and ps.
    process_alive() {
      local pid_to_check="$1"
      case "$pid_to_check" in
        [0-9]*) ;;
        *) return 1 ;;
      esac
      if kill -0 "$pid_to_check" 2>/dev/null; then
        return 0
      fi
      if command -v ps >/dev/null 2>&1 && ps -p "$pid_to_check" >/dev/null 2>&1; then
        return 0
      fi
      return 1
    }

    profile_lock_dir="$user_data_dir/.helium-managed.lock"
    lock_attempts=0
    while ! mkdir "$profile_lock_dir" 2>/dev/null; do
      lock_owner="$(cat "$profile_lock_dir/pid" 2>/dev/null || true)"
      if [ -n "$lock_owner" ] && [ "$lock_owner" != "$$" ] && ! process_alive "$lock_owner"; then
        rm -rf "$profile_lock_dir"
        continue
      fi
      if [ -z "$lock_owner" ] && [ "$lock_attempts" -ge 10 ]; then
        rm -rf "$profile_lock_dir"
        continue
      fi
      lock_attempts=$((lock_attempts + 1))
      if [ "$lock_attempts" -ge 50 ]; then
        echo "helium: another instance is preparing the profile. skipping settings merge" >&2
        exit 0
      fi
      sleep 0.1
    done
    trap 'rm -rf "$profile_lock_dir"' EXIT
    if ! printf '%s\n' "$$" > "$profile_lock_dir/pid"; then
      echo "helium: could not write $profile_lock_dir/pid. skipping settings merge" >&2
      exit 0
    fi

    lock="$user_data_dir/SingletonLock"
    if [ -e "$lock" ] || [ -L "$lock" ]; then
      stale=0
      if [ -L "$lock" ]; then
        target="$(readlink "$lock" 2>/dev/null || true)"
        host="''${target%-*}"
        pid="''${target##*-}"
        if [ "$host" = "$(uname -n)" ]; then
          case "$pid" in
            [0-9]*)
              if ! process_alive "$pid"; then
                stale=1
              fi
              ;;
            *) ;;
          esac
        fi
      fi

      if [ "$stale" -eq 1 ]; then
        current_target="$(readlink "$lock" 2>/dev/null || true)"
        if [ "$current_target" = "$target" ]; then
          rm -f "$lock" "$user_data_dir/SingletonSocket" "$user_data_dir/SingletonCookie"
        else
          echo "helium: profile at $user_data_dir is in use. skipping settings merge" >&2
          exit 0
        fi
      else
        echo "helium: profile at $user_data_dir is in use. skipping settings merge" >&2
        exit 0
      fi
    fi

    merge_json() {
      local target="$1"
      local desired="$2"
      local empty="$3"
      local state="$target.helium-managed.json"
      local target_valid=0
      local merged
      local target_tmp
      local state_tmp

      if [ ! -f "$state" ] && [ "$empty" -eq 1 ]; then
        return 0
      fi

      if [ -f "$target" ]; then
        if ${pkgs.jq}/bin/jq -e 'type == "object"' "$target" >/dev/null 2>&1; then
          target_valid=1
        else
          echo "helium: invalid JSON in $target; backing up and replacing" >&2
          cp -f "$target" "$target.invalid" 2>/dev/null || true
          rm -f "$target"
        fi
      fi

      if [ ! -f "$target" ]; then
        printf '{}\n' > "$target" || {
          echo "helium: could not write $target" >&2
          return 0
        }
      fi

      if [ ! -f "$state" ] || ! ${pkgs.jq}/bin/jq -e 'type == "object"' "$state" >/dev/null 2>&1; then
        printf '{"managed":{},"originals":{}}\n' > "$state" 2>/dev/null || true
      fi

      if [ "$target_valid" -eq 1 ]; then
        cp -f "$target" "$target.bak" 2>/dev/null || true
      fi

      merged="$target.merge.$$"
      target_tmp="$target.tmp.$$"
      state_tmp="$state.tmp.$$"
      if ${pkgs.jq}/bin/jq -f "${mergeProgram}" --slurpfile desired "$desired" --slurpfile state "$state" "$target" > "$merged"; then
        if ${pkgs.jq}/bin/jq '.file' "$merged" > "$target_tmp" && mv -f "$target_tmp" "$target"; then
          if ${pkgs.jq}/bin/jq '.state' "$merged" > "$state_tmp" && mv -f "$state_tmp" "$state"; then
            rm -f "$merged"
            if [ "$empty" -eq 1 ]; then
              rm -f "$state"
            fi
          else
            rm -f "$state_tmp" "$merged"
            echo "helium: could not update $state" >&2
          fi
        else
          rm -f "$target_tmp" "$merged"
          echo "helium: could not replace $target" >&2
        fi
      else
        rm -f "$merged"
        echo "helium: could not merge $target; leaving existing files untouched" >&2
      fi
    }

    dictionary_words() {
      local source_file="$1"
      local words_file="$2"
      local checksum_line
      local line_count
      local body_file
      local stored
      local actual

      : > "$words_file"
      [ -f "$source_file" ] || return 0

      checksum_line="$(${pkgs.gawk}/bin/awk '/^checksum_v1 = / { line = NR } END { if (line) print line }' "$source_file")"
      if [ -n "$checksum_line" ]; then
        line_count="$(${pkgs.gawk}/bin/awk 'END { print NR }' "$source_file")"
        [ "$checksum_line" -eq "$line_count" ] || return 1
        body_file="$source_file.body.$$"
        ${pkgs.gawk}/bin/awk -v stop="$checksum_line" 'NR < stop' "$source_file" > "$body_file"
        stored="$(${pkgs.gawk}/bin/awk -v line="$checksum_line" 'NR == line { sub(/^checksum_v1 = /, ""); print }' "$source_file")"
        actual="$(${pkgs.coreutils}/bin/md5sum "$body_file" | ${pkgs.coreutils}/bin/cut -d' ' -f1)"
        if [ "$stored" != "$actual" ]; then
          rm -f "$body_file"
          return 1
        fi
        LC_ALL=C ${pkgs.gawk}/bin/awk -v stop="$checksum_line" '
          NR < stop {
            sub(/^[[:space:]]+/, "");
            sub(/[[:space:]]+$/, "");
            if (length($0) > 0 && length($0) <= 99) print
          }' "$source_file" > "$words_file"
        rm -f "$body_file"
      else
        LC_ALL=C ${pkgs.gawk}/bin/awk '
          {
            sub(/^[[:space:]]+/, "");
            sub(/[[:space:]]+$/, "");
            if (length($0) > 0 && length($0) <= 99) print
          }' "$source_file" > "$words_file"
      fi
      LC_ALL=C ${pkgs.coreutils}/bin/sort -u -o "$words_file" "$words_file"
    }

    write_dictionary() {
      local target_file="$1"
      local words_file="$2"
      local target_valid="$3"
      local tmp_file="$target_file.tmp.$$"
      local verify_file="$target_file.verify.$$"
      local checksum

      if [ "$target_valid" -eq 1 ] && [ -f "$target_file" ]; then
        cp -f "$target_file" "$target_file.backup" 2>/dev/null || true
      fi

      : > "$tmp_file"
      while IFS= read -r word; do
        printf '%s\n' "$word" >> "$tmp_file"
      done < "$words_file"
      checksum="$(${pkgs.coreutils}/bin/md5sum "$tmp_file" | ${pkgs.coreutils}/bin/cut -d' ' -f1)"
      printf 'checksum_v1 = %s' "$checksum" >> "$tmp_file"
      if ! dictionary_words "$tmp_file" "$verify_file"; then
        rm -f "$tmp_file" "$verify_file"
        echo "helium: could not verify $target_file" >&2
        return 1
      fi
      rm -f "$verify_file"
      if mv -f "$tmp_file" "$target_file"; then
        return 0
      fi
      rm -f "$tmp_file"
      echo "helium: could not write $target_file" >&2
      return 1
    }

    merge_dictionary() {
      local target_file="$1"
      local desired_file="$2"
      local empty="$3"
      local state_file="$target_file.helium-managed.json"
      local current_file="$target_file.current.$$"
      local previous_file="$target_file.previous.$$"
      local remaining_file="$target_file.remaining.$$"
      local desired_sorted="$target_file.desired.$$"
      local next_file="$target_file.next.$$"
      local target_valid=0
      local state_tmp

      if [ ! -f "$state_file" ] && [ "$empty" -eq 1 ]; then
        return 0
      fi

      if [ -f "$target_file" ]; then
        if dictionary_words "$target_file" "$current_file"; then
          target_valid=1
        elif [ -f "$target_file.backup" ] && dictionary_words "$target_file.backup" "$current_file"; then
          :
        else
          : > "$current_file"
        fi
      else
        : > "$current_file"
      fi
      if [ "$target_valid" -eq 0 ] && [ -f "$target_file" ]; then
        cp -f "$target_file" "$target_file.invalid" 2>/dev/null || true
      fi

      if [ -f "$state_file" ]; then
        ${pkgs.jq}/bin/jq -r '.words[]?' "$state_file" > "$previous_file" 2>/dev/null || : > "$previous_file"
      else
        : > "$previous_file"
      fi
      LC_ALL=C ${pkgs.coreutils}/bin/sort -u -o "$previous_file" "$previous_file"
      LC_ALL=C ${pkgs.gawk}/bin/awk '
        {
          sub(/^[[:space:]]+/, "");
          sub(/[[:space:]]+$/, "");
          if (length($0) > 0 && length($0) <= 99) print
        }' "$desired_file" | LC_ALL=C ${pkgs.coreutils}/bin/sort -u > "$desired_sorted"
      LC_ALL=C ${pkgs.coreutils}/bin/comm -23 "$current_file" "$previous_file" > "$remaining_file"
      cat "$remaining_file" "$desired_sorted" | LC_ALL=C ${pkgs.coreutils}/bin/sort -u > "$next_file"

      if [ -s "$next_file" ]; then
        if write_dictionary "$target_file" "$next_file" "$target_valid"; then
          if [ -s "$desired_sorted" ]; then
            state_tmp="$state_file.tmp.$$"
            if ${pkgs.jq}/bin/jq -R -s 'split("\n") | map(select(length > 0)) | {words: .}' "$desired_sorted" > "$state_tmp" && mv -f "$state_tmp" "$state_file"; then
              :
            else
              rm -f "$state_tmp"
              echo "helium: could not write $state_file" >&2
            fi
          else
            rm -f "$state_file"
          fi
        fi
      else
        rm -f "$target_file" "$target_file.backup" "$state_file"
      fi

      rm -f "$current_file" "$previous_file" "$remaining_file" "$desired_sorted" "$next_file"
    }

    # Helium's only default-pinned extension is the built-in uBlock component,
    # so an absent pinned_extensions list means the default [uBlockOrigin]; an
    # explicit empty list is the strongest unpin state.
    set_pinned_json() {
      local target="$1"
      local mode="$2"
      local ids="$3"
      local tmp

      if [ -e "$target" ] && [ ! -f "$target" ]; then
        echo "helium: $target is not a file. skipping extension pin update" >&2
        return 0
      fi
      if [ ! -f "$target" ]; then
        printf '{}\n' > "$target" || {
          echo "helium: could not create $target" >&2
          return 0
        }
      fi
      if ! ${pkgs.jq}/bin/jq -e 'type == "object"' "$target" >/dev/null 2>&1; then
        echo "helium: invalid JSON in $target; backing up and replacing" >&2
        cp -f "$target" "$target.invalid" 2>/dev/null || true
        printf '{}\n' > "$target" || {
          echo "helium: could not write $target" >&2
          return 0
        }
      fi
      tmp="$target.tmp.$$"
      if ${pkgs.jq}/bin/jq --argjson ids "$ids" --arg mode "$mode" '
        if (.extensions | type) != "object" then
          .extensions = { }
        else
          .
        end
        | if $mode == "unpin" then
            if (.extensions.pinned_extensions | type) == "array"
            then .extensions.pinned_extensions -= $ids
            else .extensions.pinned_extensions = []
            end
          else
            reduce $ids[] as $id (.;
              if (.extensions.pinned_extensions | type) == "array" then
                if (.extensions.pinned_extensions | index($id)) == null
                then .extensions.pinned_extensions += [ $id ]
                else .
                end
              else
                .extensions.pinned_extensions = $ids
              end
            )
          end' "$target" > "$tmp"; then
        if ! mv -f "$tmp" "$target"; then
          rm -f "$tmp"
          echo "helium: could not update pinned extensions in $target" >&2
        fi
      else
        rm -f "$tmp"
        echo "helium: could not update pinned extensions in $target" >&2
      fi
    }

    unpin_json() {
      set_pinned_json "$1" unpin '${builtins.toJSON unpinExtensions}'
    }

    pin_json() {
      set_pinned_json "$1" pin '${builtins.toJSON pinExtensions}'
    }
    ${managedProfileCheck}
    ${profileSections}${
      lib.optionalString (hasPreferences || customWords != null || manageProfile) ''
        ${activeProfileGuard}
          profile_dir="$user_data_dir/$profile_directory"
          if mkdir -p "$profile_dir"; then
            merge_json "$profile_dir/Preferences" ${lib.escapeShellArg "${preferencesFile}"} ${
              if preferences == { } then "1" else "0"
            }
            ${lib.optionalString (customWords != null) ''
              merge_dictionary "$profile_dir/Custom Dictionary.txt" ${lib.escapeShellArg "${customWordsFile "default" customWords}"} ${
                if customWords == [ ] then "1" else "0"
              }
            ''}
          else
            echo "helium: could not create $profile_dir. skipping preference merge" >&2
          fi
        ${activeProfileGuardEnd}
      ''
    }${
      lib.optionalString (hasPin || hasUnpin) ''
        ${activeProfileGuard}
          profile_dir="$user_data_dir/$profile_directory"
          if mkdir -p "$profile_dir"; then
            ${lib.optionalString hasPin ''pin_json "$profile_dir/Preferences"''}
            ${lib.optionalString hasUnpin ''unpin_json "$profile_dir/Preferences"''}
          else
            echo "helium: could not create $profile_dir. skipping extension pin update" >&2
          fi
        ${activeProfileGuardEnd}
      ''
    }${
      lib.optionalString (hasLocalState || manageProfile) ''
        if mkdir -p "$user_data_dir"; then
          merge_json "$user_data_dir/Local State" ${lib.escapeShellArg "${localStateFile}"} ${
            if localState == { } then "1" else "0"
          }
        else
          echo "helium: could not create $user_data_dir. skipping Local State merge" >&2
        fi
      ''
    }
  '';

  prepareAndRun = "${prepareProfile} ${lib.escapeShellArgs flags} \"$@\"";

  makeWrapperArgs =
    lib.optionals hasProfileSetup [
      "--run"
      prepareAndRun
    ]
    ++ lib.concatMap (flag: [
      "--add-flag"
      flag
    ]) flags;
in
if !(hasFlags || hasProfileSetup) then
  package
else
  pkgs.symlinkJoin {
    name = "${package.name}-configured";
    paths = [ package ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    passthru = (package.passthru or { }) // {
      inherit prepareProfile;
    };
    postBuild = ''
      rm -f $out/bin/helium
      makeWrapper ${lib.escapeShellArg "${package}/bin/helium"} $out/bin/helium \
        ${lib.escapeShellArgs makeWrapperArgs}
    '';
  }
