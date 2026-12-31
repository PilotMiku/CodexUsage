#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:-build}"
app="$PWD/.build/Codex 用量.app"
flags=(-O)
sources=(Sources/{App,Usage,Analytics,Store,Appearance,Motion,Recap,RecapView,RecapArt,Charts,Ranking,Dashboard}.swift)
case "$mode" in
    check)
        app="$PWD/.build/Check.app"
        flags=(-D CHECK -Onone)
        sources+=(Tests/NativeCheck.swift)
        ;;
    build|install) ;;
    *) echo "用法：bash build.sh [build|install|check]" >&2; exit 2 ;;
esac
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" .build/Usage.iconset
if [[ ! -f .build/Usage.icns || Sources/Icon.swift -nt .build/Usage.icns || Assets/Usage-2.1.png -nt .build/Usage.icns ]]; then
    swift Sources/Icon.swift "$PWD/.build/Usage.iconset" "$PWD/Assets/Usage-2.1.png"
    iconutil -c icns .build/Usage.iconset -o .build/Usage.icns
fi
cp .build/Usage.icns "$app/Contents/Resources/Usage.icns"
cp Info.plist "$app/Contents/"
if [[ "$mode" == check ]]; then
    /usr/libexec/PlistBuddy -c 'Set :CFBundleIdentifier local.codex.usage.check' "$app/Contents/Info.plist"
fi
binary="$app/Contents/MacOS/CodexUsage"
for file in build.sh "${sources[@]}"; do
    if [[ ! -x "$binary" || "$file" -nt "$binary" ]]; then
        swiftc -swift-version 5 -target "$(uname -m)-apple-macos26.0" "${flags[@]}" "${sources[@]}" -o "$binary"
        break
    fi
done
codesign --force --sign - "$app"
codesign --verify --strict "$app"
if otool -L "$binary" | grep -q '/WebKit.framework/'; then
    echo '发现 WebKit 依赖' >&2; exit 1
fi
if [[ -n "$(find "$app/Contents/Resources" -type f ! -name Usage.icns -print)" ]]; then
    echo '资源目录包含额外文件，请在空的构建目录重新构建' >&2; exit 1
fi
if [[ "$mode" == check ]]; then
    "$binary" "$PWD/.build/native-${CODEX_USAGE_APPEARANCE:-light}-${CODEX_USAGE_GLASS:-hybrid}.png"
elif [[ "$mode" == install ]]; then
    dest="$HOME/Applications/Codex 用量.app"
    if [[ -e "$dest" ]]; then
        echo "应用已存在，未覆盖 $dest"
        exit 1
    fi
    mkdir -p "$HOME/Applications"
    ditto "$app" "$dest"
    codesign --verify --strict "$dest"
    echo "$dest"
else
    echo "$app"
fi
