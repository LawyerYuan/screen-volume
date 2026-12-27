#!/bin/zsh
set -eu
cd "${0:A:h}"
mkdir -p _build
flags=(-mmacosx-version-min=14.2 -fobjc-arc -std=gnu11 -O2 -Wall -Werror -framework Cocoa -framework CoreAudio -framework Carbon -framework ApplicationServices)
xcrun clang "${flags[@]}" Tests/LevelTests.m -o _build/LevelTests
_build/LevelTests
xcrun clang "${flags[@]}" Tests/ControllerTests.m Sources/{Route,Keys}.m -o _build/ControllerTests
_build/ControllerTests
app="_build/外屏音量.app"
if [[ -d _build/ScreenVolume.staged && ! -e "$app" ]]; then mv _build/ScreenVolume.staged "$app"; fi
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
xcrun clang "${flags[@]}" Sources/{Route,Keys,App}.m -o "$app/Contents/MacOS/ScreenVolume"
codesign --force --sign - --identifier local.tools.ScreenVolume "$app"
codesign --verify --strict "$app"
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
