#!/bin/zsh
set -eu
cd "${0:A:h}"
case ${1:-} in
  ""|--install|--package) ;;
  *) echo "Usage: ./build.sh [--install|--package]" >&2; exit 2 ;;
esac
mkdir -p _build
flags=(-mmacosx-version-min=14.2 -fobjc-arc -std=gnu11 -O2 -Wall -Werror -framework Cocoa -framework CoreAudio -framework Carbon -framework ApplicationServices)
xcrun clang "${flags[@]}" Tests/LevelTests.m -o _build/LevelTests
_build/LevelTests
xcrun clang "${flags[@]}" Tests/ControllerTests.m Sources/{Route,Keys,Output}.m -o _build/ControllerTests
_build/ControllerTests
xcrun clang "${flags[@]}" Tests/OutputTests.m Sources/Output.m -o _build/OutputTests
_build/OutputTests
xcrun clang "${flags[@]}" Tests/InspectOutput.m Sources/Output.m -o _build/InspectOutput
arches=()
if [[ ${1:-} == --package ]]; then arches=(-arch arm64 -arch x86_64); fi
app="_build/外屏音量.app"
if [[ -d _build/ScreenVolume.staged && ! -e "$app" ]]; then mv _build/ScreenVolume.staged "$app"; fi
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
xcrun clang "${flags[@]}" "${arches[@]}" Sources/{Route,Keys,Output,App}.m -o "$app/Contents/MacOS/ScreenVolume"
codesign --force --sign - --identifier local.tools.ScreenVolume "$app"
codesign --verify --strict --all-architectures "$app"
if [[ ${1:-} == --package ]]; then
  lipo "$app/Contents/MacOS/ScreenVolume" -verify_arch arm64 x86_64
  version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
  archive="ScreenVolume-${version}-macOS-universal.zip"
  # Only ship the executable, property list and signature. Exclude extended metadata.
  python3 package.py "$app" "_build/$archive"
  (cd _build && shasum -a 256 "$archive" > "$archive.sha256" && shasum -a 256 -c "$archive.sha256")
fi
if [[ ${1:-} == --install ]]; then
  dest="$HOME/Applications/外屏音量.app"
  if [[ -e "$dest" ]]; then
    [[ "$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$dest/Contents/Info.plist")" == local.tools.ScreenVolume ]] || exit 1
    if pgrep -x ScreenVolume > /dev/null; then echo "更新前请先退出外屏音量"; exit 1; fi
  fi
  mkdir -p "$HOME/Applications"
  ditto "$app" "$dest"
  codesign --verify --strict "$dest"
  if diff -rq "$app" "$dest" && [[ ! -e _build/ScreenVolume.staged ]]; then mv "$app" _build/ScreenVolume.staged; fi
  echo "$dest"
fi
