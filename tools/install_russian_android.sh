#!/usr/bin/env bash
# Install AKuHAK's existing Buka-based localization into an English ReHoMM4 install.
set -euo pipefail

if [[ $# != 2 ]]; then
    echo "Usage: $0 <adb-device-serial> <Heroes4_Russification.7z>" >&2
    exit 2
fi

device="$1"
archive="$2"
archive_sha=c1cfba8694c0698b038edd8fb4fc01c662de321dc6cd09f879ee3ddfed1181c5
overlay_sha=450c01e379f0d4132a6564e0e6bb4ef34b539ef853bef0c3316ce3459327753f
app_id=games.hazzard.heroes4
app_dir="/sdcard/Android/data/$app_id/files"
game="$app_dir/game"
overlay="$game/Data/new.h4r"
maps="$game/maps/RUS"
adb_device=(adb -s "$device")

hash_file() {
    shasum -a 256 < "$1" | awk '{print $1}'
}

"${adb_device[@]}" shell "test -f '$game/Data/heroes4.h4r' && test -d '$game/maps'"
game_language=$("${adb_device[@]}" shell "if test -f '$app_dir/player/language'; then cat '$app_dir/player/language'; fi")
if [[ "${game_language:-en}" != en ]] || "${adb_device[@]}" shell "test -e '$game/rehomm4-language'"; then
    echo "Use an English GOG installation with English selected as the game language." >&2
    exit 1
fi

# Do not replace an existing overlay, since new.h4r can also carry other mods.
existing_sha=$("${adb_device[@]}" shell "if test -f '$overlay'; then sha256sum '$overlay'; fi" | awk '{print $1}')
if [[ -n "$existing_sha" && "$existing_sha" != "$overlay_sha" ]]; then
    echo "The game already has a different Data/new.h4r. Move it aside before installing." >&2
    exit 1
fi

"${adb_device[@]}" shell am force-stop "$app_id"
if [[ -z "$existing_sha" ]]; then
    "${adb_device[@]}" push "$temp_dir/Data/new.h4r" "$overlay.pending"
    remote_sha=$("${adb_device[@]}" shell "sha256sum '$overlay.pending'" | awk '{print $1}')
    if [[ "$remote_sha" != "$overlay_sha" ]]; then
        echo "The transferred resource archive failed its checksum." >&2
        exit 1
    fi
    "${adb_device[@]}" shell "test ! -e '$overlay' && mv '$overlay.pending' '$overlay'"
fi

if "${adb_device[@]}" shell "test -e '$maps'"; then
    echo "The maps/RUS directory already exists and was kept."
else
    "${adb_device[@]}" push "$temp_dir/Maps/RUS" "$maps.pending"
    "${adb_device[@]}" shell "test ! -e '$maps' && mv '$maps.pending' '$maps'"
fi
"${adb_device[@]}" shell am start -n "$app_id/.HeroesActivity"
