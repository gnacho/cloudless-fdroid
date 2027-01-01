#!/bin/bash
# Maintains the F-Droid repository at https://fdroid.cloudless.club/repo.
#
#   ./publish.sh add <apk> [--fastlane <dir>]   add a signed release APK
#   ./publish.sh github <owner/repo>            add the APK of its latest GitHub release
#   ./publish.sh update                         regenerate and sign the index only
#   ./publish.sh deploy                         upload repo/ and archive/ to the server
#
# add and github regenerate the index; nothing is uploaded until deploy.
#
# Needs fdroidserver (`uv tool install fdroidserver`), the Android SDK
# (ANDROID_HOME, default ~/Android/Sdk) and, outside git:
#   CLOUDLESS_FDROID_KEYSTORE  default ~/.android-keys/cloudless-fdroid-repo.jks
#   CLOUDLESS_FDROID_SECRETS   default ~/.android-keys/cloudless-fdroid-repo.secrets
#                              (exports FDROID_KEY_STORE_PASS and FDROID_KEY_PASS)
#   CLOUDLESS_FDROID_STATE     default ~/.local/share/cloudless-fdroid
#
# The state directory holds every APK the repository serves. It lives outside
# git because APKs do not belong in it; losing it costs the archive of older
# versions, nothing else, and the server keeps a copy of the same files.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")" && pwd)
STATE=${CLOUDLESS_FDROID_STATE:-$HOME/.local/share/cloudless-fdroid}
export CLOUDLESS_FDROID_KEYSTORE=${CLOUDLESS_FDROID_KEYSTORE:-$HOME/.android-keys/cloudless-fdroid-repo.jks}
SECRETS=${CLOUDLESS_FDROID_SECRETS:-$HOME/.android-keys/cloudless-fdroid-repo.secrets}
export ANDROID_HOME=${ANDROID_HOME:-$HOME/Android/Sdk}
HOST=root@nodo2.domatix.cloud
PORT=22222
CT=2111
DEST=/opt/cloudless-fdroid

die() { echo "$*" >&2; exit 1; }
BT=$(find "$ANDROID_HOME/build-tools" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)
[ -x "$BT/apksigner" ] || die "no build-tools under $ANDROID_HOME"

# Package -> expected signer, from apps.tsv.
cert_of() { awk -F'\t' -v p="$1" '!/^#/ && $1==p {print $3}' "$ROOT/apps.tsv"; }
source_of() { awk -F'\t' -v p="$1" '!/^#/ && $1==p {print $4}' "$ROOT/apps.tsv"; }
pkg_of_repo() { awk -F'\t' -v r="$1" '!/^#/ && $2==r {print $1}' "$ROOT/apps.tsv"; }
badging() { "$BT/aapt2" dump badging "$1" | sed -n 1p; }

prepare() {
    mkdir -p "$STATE/repo" "$STATE/archive" "$STATE/metadata"
    cp "$ROOT/config.yml" "$STATE/config.yml"
    chmod 600 "$STATE/config.yml"
    # repo_icon is read relative to the working directory and copied into
    # repo/icons/ by `fdroid update`; anywhere else it becomes a placeholder.
    cp "$ROOT/icon.png" "$STATE/icon.png"
}

update() {
    [ -f "$SECRETS" ] || die "missing $SECRETS"
    [ -f "$CLOUDLESS_FDROID_KEYSTORE" ] || die "missing $CLOUDLESS_FDROID_KEYSTORE"
    command -v fdroid >/dev/null || die "fdroid not found: uv tool install fdroidserver"
    # shellcheck disable=SC1090
    . "$SECRETS"
    prepare
    # The metadata files are copied fresh each time, and each one is told its
    # newest versionCode: fdroidserver only reads fastlane changelogs/<code>.txt
    # for the CurrentVersionCode.
    for yml in "$ROOT"/metadata/*.yml; do
        pkg=$(basename "$yml" .yml)
        cp "$yml" "$STATE/metadata/"
        # Apps without fastlane metadata of their own keep their icon (and any
        # localized text) here; apps with it get it through add --fastlane.
        if [ -d "$ROOT/metadata/$pkg" ]; then
            rm -rf "${STATE:?}/metadata/$pkg"
            cp -R "$ROOT/metadata/$pkg" "$STATE/metadata/$pkg"
        fi
        # Every APK served, oldest first, as "versionCode versionName".
        local served=""
        for apk in $(find "$STATE/repo" "$STATE/archive" -maxdepth 1 -name "${pkg}_*.apk" \
            | sed -n "s/.*_\([0-9]*\)\.apk$/\1 &/p" | sort -n | cut -d' ' -f2); do
            v=$(badging "$apk" | sed -n "s/.*versionName='\([^']*\)'.*/\1/p")
            c=$(sed -n "s/.*_\([0-9]*\)\.apk$/\1/p" <<<"$apk")
            served+="$c $v"$'\n'
        done
        [ -n "$served" ] || continue
        # Beta channel: the recommended version (CurrentVersionCode) is the newest
        # stable one. A versionName with -alpha, -beta, -rc or -dev is a pre-release;
        # fdroidserver marks every version above CurrentVersionCode with the Beta
        # release channel, and the client only offers those to users who turn on
        # unstable/beta updates. An app with only pre-releases recommends its newest.
        local cur
        cur=$(grep -viE -- '-(alpha|beta|rc|dev)' <<<"$served" | sed '/^$/d' | tail -1)
        [ -n "$cur" ] || cur=$(sed '/^$/d' <<<"$served" | tail -1)
        local code=${cur%% *} name=${cur#* }
        # The CurrentVersionCode entry goes last: when an app's whatsNew is not
        # per version, fdroidserver attaches it to the last entry of Builds only
        # (index.py), and a beta listed last would carry the stable's notes. With
        # per-version fastlane changelogs (revela) each version keeps its own.
        # fdroidserver also moves to the archive any APK Builds does not list. Nothing is built here: the entries just name every APK served.
        # Not `disable:`, which makes update delete the APK.
        builds=""
        while read -r c v; do
            [ -n "$c" ] && [ "$c" != "$code" ] || continue
            builds+=$(printf '\n  - versionName: %s\n    versionCode: %s\n    commit: v%s' "$v" "$c" "$v")
        done <<<"$served"
        builds+=$(printf '\n  - versionName: %s\n    versionCode: %s\n    commit: v%s' "$name" "$code" "$name")
        printf '\nCurrentVersion: %s\nCurrentVersionCode: %s\nBuilds:%s\n' "$name" "$code" "$builds" \
            >> "$STATE/metadata/$pkg.yml"
    done
    (cd "$STATE" && fdroid update --pretty)
    fp=$(keytool -list -keystore "$CLOUDLESS_FDROID_KEYSTORE" -storepass "$FDROID_KEY_STORE_PASS" \
        -alias cloudless-fdroid-repo 2>/dev/null | sed -n 's/.*SHA-256): //p' | tr -d ': ')
    echo "repository fingerprint: $fp"
}

add() {
    local apk=$1 fastlane=${2:-}
    [ -f "$apk" ] || die "no such file: $apk"
    local b pkg code name want cert
    b=$(badging "$apk")
    pkg=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" <<<"$b")
    code=$(sed -n "s/.*versionCode='\([0-9]*\)'.*/\1/p" <<<"$b")
    name=$(sed -n "s/.*versionName='\([^']*\)'.*/\1/p" <<<"$b")
    want=$(cert_of "$pkg")
    [ -n "$want" ] || die "$pkg is not listed in apps.tsv"
    cert=$("$BT/apksigner" verify --print-certs "$apk" | sed -n 's/.*certificate SHA-256 digest: //p' | sed -n 1p)
    [ "$cert" = "$want" ] || die "$pkg signed with $cert, expected $want"
    if [ -n "$fastlane" ]; then
        [ -d "$fastlane" ] || die "no such directory: $fastlane"
        mkdir -p "$STATE/metadata"
        rm -rf "${STATE:?}/metadata/$pkg"
        cp -R "$fastlane" "$STATE/metadata/$pkg"
    fi
    prepare
    local target="$STATE/repo/${pkg}_$code.apk"
    if [ -f "$target" ] && ! cmp -s "$apk" "$target"; then
        # Same versionCode, different file: phones that have the first one
        # would never be offered the second. The app has to bump versionCode.
        die "$target already exists with different contents"
    fi
    [ -f "$STATE/archive/${pkg}_$code.apk" ] && die "$pkg $code is already in the archive"
    cp "$apk" "$target"
    echo "added $pkg $name ($code)"
}

github() {
    local repo=$1 pkg tmp
    pkg=$(pkg_of_repo "$repo")
    [ -n "$pkg" ] || die "$repo is not listed in apps.tsv"
    # The APK on GitHub Releases is not always the one for this repository:
    # Allo attaches its `github` flavour, with the in-app updater, and is
    # published here from its `fdroid` build with add --fastlane.
    [ "$(source_of "$pkg")" = add ] && die "$pkg is published with add (its fdroid build and --fastlane), not from GitHub Releases"
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' RETURN
    gh release download -R "$repo" --pattern '*.apk' -D "$tmp"
    [ "$(find "$tmp" -name '*.apk' | wc -l)" = 1 ] || die "the latest release of $repo has no single APK"
    add "$(find "$tmp" -name '*.apk')"
}

deploy() {
    [ -f "$STATE/repo/index-v2.json" ] || die "nothing to deploy: run update first"
    # Unpacked next to the live copy and swapped in with two renames, so a
    # client never reads an index that names an APK not uploaded yet.
    tar -C "$STATE" -czf - repo archive | ssh -p $PORT $HOST \
        "pct exec $CT -- bash -c 'set -e; rm -rf $DEST.new; mkdir -p $DEST.new; tar -xzf - -C $DEST.new; chown -R www-data:www-data $DEST.new; chmod -R a+rX $DEST.new; if [ -d $DEST ]; then mv $DEST $DEST.old; fi; mv $DEST.new $DEST; rm -rf $DEST.old'"
    echo "deployed to $DEST on CT $CT"
}

cmd=${1:-}
case $cmd in
    add)
        [ $# -ge 2 ] || die "usage: $0 add <apk> [--fastlane <dir>]"
        fl=""
        if [ "${3:-}" = "--fastlane" ]; then fl=${4:?--fastlane needs a directory}; fi
        add "$2" "$fl"; update ;;
    github)
        [ $# -eq 2 ] || die "usage: $0 github <owner/repo>"
        github "$2"; update ;;
    update) update ;;
    deploy) deploy ;;
    *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
