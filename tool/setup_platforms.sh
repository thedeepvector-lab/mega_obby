#!/usr/bin/env bash
# Generates the android/ and ios/ host projects for Mega Obby Challenge and
# applies what the game needs on top of `flutter create`:
#
#   * app label "Mega Obby", minSdk 23, release signing from android/key.properties
#   * immersive full-screen friendly settings, all orientations allowed (menus
#     lock portrait, gameplay locks landscape at runtime)
#   * iOS: full-screen requirement (so orientation locks work on iPad), iOS 13 target
#   * launcher icons + native splash via the generators
#
# Safe to re-run: every patch checks whether it has already been applied.
#
#   ./tool/setup_platforms.sh            # from the project root
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ] || [ ! -d ios ]; then
  flutter create --org com.megaobby --project-name mega_obby --platforms=android,ios .
  # flutter create adds a counter-app widget test; the game ships its own tests.
  rm -f test/widget_test.dart
fi

if [ ! -f assets/branding/icon.png ]; then
  python3 tool/make_branding.py
fi

if [ "${SKIP_BRANDING:-0}" != "1" ]; then
  flutter pub get >/dev/null
  dart run flutter_launcher_icons
  dart run flutter_native_splash:create
fi

python3 - <<'PY'
import pathlib, re

def patch(path, fn):
    p = pathlib.Path(path)
    if not p.exists():
        print(f"skip  {path} (not found)")
        return
    before = p.read_text()
    after = fn(before)
    if after != before:
        p.write_text(after)
        print(f"patch {path}")
    else:
        print(f"ok    {path}")

def main_manifest(s):
    s = s.replace('android:label="mega_obby"', 'android:label="Mega Obby"')
    # Keep the game running smoothly on notch devices and avoid restarts on resize.
    if 'android:resizeableActivity' not in s:
        s = s.replace('<activity', '<activity\n            android:resizeableActivity="false"', 1)
    return s
patch("android/app/src/main/AndroidManifest.xml", main_manifest)

def app_gradle(s):
    s = re.sub(r"minSdk(Version)?\s*=?\s*flutter\.minSdkVersion", "minSdk = 23", s)
    if "keystoreProperties" not in s:
        s = s.replace("android {", '''def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystorePropertiesFile.withReader("UTF-8") { reader -> keystoreProperties.load(reader) }
}

android {''', 1)
        s = s.replace("    buildTypes {", '''    signingConfigs {
        release {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"]
                keyPassword = keystoreProperties["keyPassword"]
                storeFile = file(keystoreProperties["storeFile"])
                storePassword = keystoreProperties["storePassword"]
            }
        }
    }

    buildTypes {''', 1)
        s = re.sub(r"signingConfig = signingConfigs\.debug", "signingConfig = keystorePropertiesFile.exists() ? signingConfigs.release : signingConfigs.debug", s, count=1)
    return s
patch("android/app/build.gradle", app_gradle)

def app_gradle_kts(s):
    s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 23", s)
    if "keystoreProperties" not in s:
        s = s.replace("android {", '''val keystoreProperties = java.util.Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) keystorePropertiesFile.inputStream().use { keystoreProperties.load(it) }

android {''', 1)
        s = s.replace("    buildTypes {", '''    signingConfigs {
        create("release") {
            if (keystorePropertiesFile.exists()) {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {''', 1)
        s = re.sub(r'signingConfig = signingConfigs\.getByName\("debug"\)', 'signingConfig = if (keystorePropertiesFile.exists()) signingConfigs.getByName("release") else signingConfigs.getByName("debug")', s, count=1)
    return s
patch("android/app/build.gradle.kts", app_gradle_kts)

def info_plist(s):
    add = ""
    if "UIRequiresFullScreen" not in s:
        add += "\t<key>UIRequiresFullScreen</key>\n\t<true/>\n"
    if "UIStatusBarHidden" not in s:
        add += "\t<key>UIStatusBarHidden</key>\n\t<true/>\n"
    if add:
        i = s.rfind("</dict>")
        s = s[:i] + add + s[i:]
    s = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", r"\1Mega Obby\2", s)
    return s
patch("ios/Runner/Info.plist", info_plist)

def pbxproj(s):
    return re.sub(r"IPHONEOS_DEPLOYMENT_TARGET = 1[0-2](\.\d+)?;", "IPHONEOS_DEPLOYMENT_TARGET = 13.0;", s)
patch("ios/Runner.xcodeproj/project.pbxproj", pbxproj)
PY

echo "Platform projects ready. Next: flutter run"
