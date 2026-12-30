#!/usr/bin/env bash
set -euo pipefail

repo_root=$(cd "$(dirname "$0")/.." && pwd)
godot_bin=${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}
dist_root="$repo_root/dist"
version=$(sed -n 's/^config\/version="\([0-9][0-9.]*\(-rc\.[0-9][0-9]*\)\{0,1\}\)"$/\1/p' "$repo_root/app/project.godot")
if [ -z "$version" ]; then
  echo "The native app version is missing or malformed." >&2
  exit 2
fi
mac_dir="$dist_root/FM-Port-Native-macOS-Universal-v$version"
mac_app="$mac_dir/FM Port Native.app"
mac_studio="$mac_dir/FM Card Studio.app"
windows_dir="$dist_root/FM-Port-Native-Windows-x64-v$version"
mac_zip="$dist_root/FM-Port-Native-macOS-Universal-v$version.zip"
windows_zip="$dist_root/FM-Port-Native-Windows-x64-v$version.zip"
universal_build="$repo_root/build-universal"
windows_build=${FM_WINDOWS_BUILD_DIR:-"$repo_root/build-windows-x64"}

if [ ! -x "$godot_bin" ]; then
  echo "Godot 4.6.3 was not found at $godot_bin" >&2
  exit 2
fi
godot_version=$("$godot_bin" --version | head -n 1)
case "$godot_version" in
  4.6.3.*) ;;
  *) echo "Packaging requires Godot 4.6.3; found $godot_version" >&2; exit 2 ;;
esac
case "$dist_root" in
  "$repo_root"/dist) ;;
  *) echo "Refusing unexpected package destination: $dist_root" >&2; exit 3 ;;
esac
for target in "$mac_dir" "$windows_dir" "$mac_zip" "$windows_zip"; do
  if [ -e "$target" ]; then
    echo "Preserving existing artifact: $target. Move it aside or choose a new version before packaging." >&2
    exit 3
  fi
done

cmake -S "$repo_root" -B "$universal_build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  '-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64' \
  -DCMAKE_OSX_DEPLOYMENT_TARGET=13.3 \
  -DBUILD_TESTING=OFF \
  -DFM_IMPORT_INTEGRATION_CUE=
cmake --build "$universal_build" --parallel --target fm-import fmcore-bridge

for binary in \
  "$universal_build/components/fmimport/fm-import" \
  "$universal_build/components/fmcore/fmcore-bridge"; do
  architectures=$(lipo -archs "$binary")
  case " $architectures " in *" arm64 "*) ;; *) echo "Missing arm64 slice: $binary" >&2; exit 4 ;; esac
  case " $architectures " in *" x86_64 "*) ;; *) echo "Missing x86_64 slice: $binary" >&2; exit 4 ;; esac
done

# A Windows package is not complete without both native helpers. Fail before
# creating either package if the cross-toolchain is missing or the build fails.
bash "$repo_root/scripts/build_windows_helpers.sh"
mkdir -p "$mac_dir" "$windows_dir"

"$godot_bin" --headless --path "$repo_root/app" --export-release macOS "$mac_app"

mac_support="$mac_app/Contents/Resources/support"
mkdir -p "$mac_support/bin" "$mac_support/docs" "$mac_support/licenses" "$mac_support/samples"
cp "$universal_build/components/fmimport/fm-import" "$mac_support/bin/fm-import"
cp "$universal_build/components/fmcore/fmcore-bridge" "$mac_support/bin/fmcore-bridge"
cp "$repo_root/LICENSE" "$mac_support/licenses/FM_PORT_LICENSE.txt"
cp "$repo_root/components/fmcore/LICENSE" "$mac_support/licenses/FMCORE_LICENSE.txt"
cp "$repo_root/components/fmcore/THIRD_PARTY_NOTICES.md" "$mac_support/licenses/FMCORE_THIRD_PARTY_NOTICES.md"
cp "$repo_root/components/fmimport/THIRD_PARTY_NOTICES.md" "$mac_support/licenses/FMIMPORT_THIRD_PARTY_NOTICES.md"
cp "$repo_root/licenses/GODOT_ENGINE.txt" "$mac_support/licenses/GODOT_ENGINE.txt"
cp "$repo_root/THIRD_PARTY_NOTICES.md" "$mac_support/THIRD_PARTY_NOTICES.md"
cp "$repo_root/packaging/README_PACKAGE.md" "$mac_support/README.md"
cp "$repo_root/schemas/native-content.schema.json" "$mac_support/docs/native-content.schema.json"
cp "$repo_root/schemas/fmcore-bridge.schema.json" "$mac_support/docs/fmcore-bridge.schema.json"
cp "$repo_root/schemas/retail-campaign.schema.json" "$mac_support/docs/retail-campaign.schema.json"
cp "$repo_root/schemas/retail-ui-cache.schema.json" "$mac_support/docs/retail-ui-cache.schema.json"
cp "$repo_root/schemas/retail-ui-cache-v2.schema.json" "$mac_support/docs/retail-ui-cache-v2.schema.json"
cp "$repo_root/schemas/retail-screen-layout.schema.json" "$mac_support/docs/retail-screen-layout.schema.json"
cp "$repo_root/components/fmimport/docs/NATIVE_CONTENT_CONTRACT.md" "$mac_support/docs/NATIVE_CONTENT_CONTRACT.md"
cp "$repo_root/components/fmimport/docs/RETAIL_UI_CACHE_CONTRACT.md" "$mac_support/docs/RETAIL_UI_CACHE_CONTRACT.md"
cp "$repo_root/components/fmimport/docs/RETAIL_UI_CACHE_VERIFICATION.md" "$mac_support/docs/RETAIL_UI_CACHE_VERIFICATION.md"
cp "$repo_root/components/fmimport/docs/RETAIL_UI_V2_CONTRACT.md" "$mac_support/docs/RETAIL_UI_V2_CONTRACT.md"
cp "$repo_root/components/fmcore/docs/RETAIL_BRIDGE_V1.md" "$mac_support/docs/RETAIL_BRIDGE_V1.md"
cp "$repo_root/components/fmcore/docs/CAMPAIGN_V1.md" "$mac_support/docs/CAMPAIGN_V1.md"
cp "$repo_root/research/USA_CAMPAIGN_V03_CONTRACT.md" "$mac_support/docs/USA_CAMPAIGN_V03_CONTRACT.md"
cp "$repo_root/research/USA_UI_CARD_V04_CONTRACT.md" "$mac_support/docs/USA_UI_CARD_V04_CONTRACT.md"
cp "$repo_root/research/USA_UI_TRACE_V05_CONTRACT.md" "$mac_support/docs/USA_UI_TRACE_V05_CONTRACT.md"
cp "$repo_root/research/USA_UI_MENU_V06_CONTRACT.md" "$mac_support/docs/USA_UI_MENU_V06_CONTRACT.md"
cp "$repo_root/research/USA_UI_RASTER_V07_CONTRACT.md" "$mac_support/docs/USA_UI_RASTER_V07_CONTRACT.md"
cp "$repo_root/docs/UI_FIDELITY_V07.md" "$mac_support/docs/UI_FIDELITY_V07.md"
cp "$repo_root/docs/CARD_STUDIO.md" "$mac_support/docs/CARD_STUDIO.md"
cp "$repo_root/docs/DUEL_AND_STORY_V09.md" "$mac_support/docs/DUEL_AND_STORY_V09.md"
cp "$repo_root/docs/NATIVE_V010.md" "$mac_support/docs/NATIVE_V010.md"
cp "$repo_root/docs/NATIVE_V011.md" "$mac_support/docs/NATIVE_V011.md"
cp "$repo_root/docs/NATIVE_V012.md" "$mac_support/docs/NATIVE_V012.md"
cp "$repo_root/docs/DUEL_TABLE.md" "$repo_root/docs/TWO_PLAYER.md" "$repo_root/docs/SPOILS.md" "$repo_root/docs/CONTROLLER.md" "$mac_support/docs/"
cp "$repo_root/docs"/VERIFY_V012*.md "$repo_root/docs"/VERIFY_V1*.md "$repo_root/docs/TESTING_V1.md" "$mac_support/docs/"
cp "$repo_root/samples/Asterion-Wayfinder.fmpack" "$mac_support/samples/Asterion-Wayfinder.fmpack"
chmod 755 "$mac_support/bin/fm-import" "$mac_support/bin/fmcore-bridge"
codesign --force --deep --sign - "$mac_app"
ditto "$mac_app" "$mac_studio"
mv "$mac_studio/Contents/MacOS/FM Port Native" "$mac_studio/Contents/MacOS/FM Card Studio"
mv "$mac_studio/Contents/Resources/FM Port Native.pck" "$mac_studio/Contents/Resources/FM Card Studio.pck"
for studio_key in CFBundleExecutable CFBundleDisplayName CFBundleName; do
  plutil -replace "$studio_key" -string 'FM Card Studio' "$mac_studio/Contents/Info.plist"
done
plutil -replace CFBundleIdentifier -string 'org.fmport.cardstudio' "$mac_studio/Contents/Info.plist"
codesign --force --deep --sign - "$mac_studio"
codesign --verify --deep --strict "$mac_app"
codesign --verify --deep --strict "$mac_studio"
cp "$repo_root/packaging/README_PACKAGE.md" "$mac_dir/README.md"

"$godot_bin" --headless --path "$repo_root/app" --export-release "Windows Desktop" "$windows_dir/FM Port Native.exe"
cp "$windows_dir/FM Port Native.exe" "$windows_dir/FM Card Studio.exe"
cp "$windows_dir/FM Port Native.pck" "$windows_dir/FM Card Studio.pck"
windows_support="$windows_dir/support"
mkdir -p "$windows_support/bin" "$windows_support/docs" "$windows_support/licenses" "$windows_support/source" "$windows_support/samples"
cp "$windows_build/components/fmimport/fm-import.exe" "$windows_support/bin/fm-import.exe"
cp "$windows_build/components/fmcore/fmcore-bridge.exe" "$windows_support/bin/fmcore-bridge.exe"
cp "$repo_root/LICENSE" "$windows_support/licenses/FM_PORT_LICENSE.txt"
cp "$repo_root/components/fmcore/LICENSE" "$windows_support/licenses/FMCORE_LICENSE.txt"
cp "$repo_root/components/fmcore/THIRD_PARTY_NOTICES.md" "$windows_support/licenses/FMCORE_THIRD_PARTY_NOTICES.md"
cp "$repo_root/components/fmimport/THIRD_PARTY_NOTICES.md" "$windows_support/licenses/FMIMPORT_THIRD_PARTY_NOTICES.md"
cp "$repo_root/licenses/GODOT_ENGINE.txt" "$windows_support/licenses/GODOT_ENGINE.txt"
cp "$repo_root/licenses/GCC_COPYING_RUNTIME.txt" "$windows_support/licenses/GCC_COPYING_RUNTIME.txt"
cp "$repo_root/licenses/GCC_COPYING3.txt" "$windows_support/licenses/GCC_COPYING3.txt"
cp "$repo_root/licenses/MINGW_RUNTIME.txt" "$windows_support/licenses/MINGW_RUNTIME.txt"
cp "$repo_root/licenses/WINPTHREADS_COPYING.txt" "$windows_support/licenses/WINPTHREADS_COPYING.txt"
cp "$repo_root/THIRD_PARTY_NOTICES.md" "$windows_support/THIRD_PARTY_NOTICES.md"
cp "$repo_root/schemas/native-content.schema.json" "$windows_support/docs/native-content.schema.json"
cp "$repo_root/schemas/fmcore-bridge.schema.json" "$windows_support/docs/fmcore-bridge.schema.json"
cp "$repo_root/schemas/retail-campaign.schema.json" "$windows_support/docs/retail-campaign.schema.json"
cp "$repo_root/schemas/retail-ui-cache.schema.json" "$windows_support/docs/retail-ui-cache.schema.json"
cp "$repo_root/schemas/retail-ui-cache-v2.schema.json" "$windows_support/docs/retail-ui-cache-v2.schema.json"
cp "$repo_root/schemas/retail-screen-layout.schema.json" "$windows_support/docs/retail-screen-layout.schema.json"
cp "$repo_root/components/fmimport/docs/NATIVE_CONTENT_CONTRACT.md" "$windows_support/docs/NATIVE_CONTENT_CONTRACT.md"
cp "$repo_root/components/fmimport/docs/RETAIL_UI_CACHE_CONTRACT.md" "$windows_support/docs/RETAIL_UI_CACHE_CONTRACT.md"
cp "$repo_root/components/fmimport/docs/RETAIL_UI_CACHE_VERIFICATION.md" "$windows_support/docs/RETAIL_UI_CACHE_VERIFICATION.md"
cp "$repo_root/components/fmimport/docs/RETAIL_UI_V2_CONTRACT.md" "$windows_support/docs/RETAIL_UI_V2_CONTRACT.md"
cp "$repo_root/components/fmcore/docs/RETAIL_BRIDGE_V1.md" "$windows_support/docs/RETAIL_BRIDGE_V1.md"
cp "$repo_root/components/fmcore/docs/CAMPAIGN_V1.md" "$windows_support/docs/CAMPAIGN_V1.md"
cp "$repo_root/research/USA_CAMPAIGN_V03_CONTRACT.md" "$windows_support/docs/USA_CAMPAIGN_V03_CONTRACT.md"
cp "$repo_root/research/USA_UI_CARD_V04_CONTRACT.md" "$windows_support/docs/USA_UI_CARD_V04_CONTRACT.md"
cp "$repo_root/research/USA_UI_TRACE_V05_CONTRACT.md" "$windows_support/docs/USA_UI_TRACE_V05_CONTRACT.md"
cp "$repo_root/research/USA_UI_MENU_V06_CONTRACT.md" "$windows_support/docs/USA_UI_MENU_V06_CONTRACT.md"
cp "$repo_root/research/USA_UI_RASTER_V07_CONTRACT.md" "$windows_support/docs/USA_UI_RASTER_V07_CONTRACT.md"
cp "$repo_root/docs/UI_FIDELITY_V07.md" "$windows_support/docs/UI_FIDELITY_V07.md"
cp "$repo_root/packaging/README_PACKAGE.md" "$windows_dir/README.md"
cp "$repo_root/docs/CARD_STUDIO.md" "$windows_support/docs/CARD_STUDIO.md"
cp "$repo_root/docs/DUEL_AND_STORY_V09.md" "$windows_support/docs/DUEL_AND_STORY_V09.md"
cp "$repo_root/docs/NATIVE_V010.md" "$windows_support/docs/NATIVE_V010.md"
cp "$repo_root/docs/NATIVE_V011.md" "$windows_support/docs/NATIVE_V011.md"
cp "$repo_root/docs/NATIVE_V012.md" "$windows_support/docs/NATIVE_V012.md"
cp "$repo_root/docs/DUEL_TABLE.md" "$repo_root/docs/TWO_PLAYER.md" "$repo_root/docs/SPOILS.md" "$repo_root/docs/CONTROLLER.md" "$windows_support/docs/"
cp "$repo_root/docs"/VERIFY_V012*.md "$repo_root/docs"/VERIFY_V1*.md "$repo_root/docs/TESTING_V1.md" "$windows_support/docs/"
cp "$repo_root/packaging/BUILD_WINDOWS.md" "$windows_dir/BUILD_WINDOWS.md"
cp "$repo_root/samples/Asterion-Wayfinder.fmpack" "$windows_support/samples/Asterion-Wayfinder.fmpack"
cp "$repo_root/CMakeLists.txt" "$windows_support/source/CMakeLists.txt"
cp "$repo_root/LICENSE" "$windows_support/source/LICENSE"
cp "$repo_root/README.md" "$windows_support/source/README.md"
cp "$repo_root/THIRD_PARTY_NOTICES.md" "$windows_support/source/THIRD_PARTY_NOTICES.md"
rsync -a --exclude build "$repo_root/components/" "$windows_support/source/components/"
rsync -a --exclude VERIFICATION_REPORT.md "$repo_root/docs/" "$windows_support/source/docs/"
rsync -a "$repo_root/schemas/" "$windows_support/source/schemas/"

"$repo_root/scripts/audit_package.sh" "$mac_dir" "$windows_dir"

ditto -c -k --sequesterRsrc --keepParent "$mac_dir" "$mac_zip"
ditto -c -k --sequesterRsrc --keepParent "$windows_dir" "$windows_zip"

echo "Packaged: $mac_app"
echo "Packaged: $mac_zip"
echo "Packaged Windows x64 player and native helpers: $windows_dir"
echo "Packaged Windows ZIP: $windows_zip"
echo "Windows runtime acceptance still requires a physical Windows 10/11 PC."
