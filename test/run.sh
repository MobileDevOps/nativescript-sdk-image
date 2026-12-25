#!/bin/bash
# Runs inside the image: checks the tools, creates a new NativeScript sample app and builds
# it with ns-build.
set -euo pipefail

uname -m
java -version
java -version 2>&1 | grep 'version "21\.'
node --version
npm --version
yarn --version
pnpm --version
ns --version
ns --version | grep -x "$NATIVESCRIPT_VERSION"
sdkmanager --list_installed

# Usage and error reporting are off
ns usage-reporting status | grep -i "disabled"
ns error-reporting status | grep -i "disabled"

# The doctor finds the JDK and the Android SDK. Only the emulator is missing.
NS_SKIP_ENV_CHECK="" ns doctor android > /tmp/doctor.log 2>&1 || true
grep "A compatible Android SDK for compilation is found" /tmp/doctor.log
grep "The Java Development Kit (JDK) is installed and is configured properly" /tmp/doctor.log

apksigner="$(find "$ANDROID_HOME/build-tools" -name apksigner | sort -V | tail -n 1)"

# A new app, the same way as in the README. It belongs to another user, like a mounted
# folder of a Linux host.
cd "$HOME/app"
ns create sample --template @nativescript/template-blank-ts --appid net.mobiledevops.sample
chown -R 1000:1000 sample
cd sample

# Signed release build, with different passwords for the key store and the key
export ANDROID_KEYSTORE_PASSWORD="sample-store-pass" ANDROID_KEY_ALIAS="upload" ANDROID_KEY_PASSWORD="sample-key-pass"
keytool -genkeypair -noprompt -storetype JKS -keystore /tmp/sample.keystore -alias "$ANDROID_KEY_ALIAS" \
  -keyalg RSA -keysize 2048 -validity 1 -dname "CN=nativescript-sdk-image test" \
  -storepass "$ANDROID_KEYSTORE_PASSWORD" -keypass "$ANDROID_KEY_PASSWORD"
ANDROID_KEYSTORE_FILE=/tmp/sample.keystore ns-build 2>&1 | tee /tmp/build.log
"$apksigner" verify --print-certs dist/app-release.apk | grep "CN=nativescript-sdk-image test"
jarsigner -verify -verbose -certs dist/app-release.aab > /tmp/aab.txt
grep "jar verified" /tmp/aab.txt
grep -m 1 "CN=nativescript-sdk-image test" /tmp/aab.txt

# The APK has to contain the JavaScript bundle and the runtime for arm64
unzip -l dist/app-release.apk > /tmp/apk.txt
grep "assets/app/bundle" /tmp/apk.txt
grep "lib/arm64-v8a/libNativeScript.so" /tmp/apk.txt

# The log must not contain the passwords
if grep -E "sample-(store|key)-pass" /tmp/build.log; then
  echo "The build log contains a password" >&2
  exit 1
fi

# The image has to contain all SDK packages of a new app
if grep -E "^(Preparing \"Install|Installing) " /tmp/build.log; then
  echo "The build downloaded SDK packages that are missing in the image" >&2
  exit 1
fi

# The created files belong to the owner of the project
if find . -not -user 1000 | grep .; then
  echo "ns-build left files of root in the project" >&2
  exit 1
fi

# A key store as base64 in a variable, with one password for the key store and the key
unset ANDROID_KEY_PASSWORD
export ANDROID_KEYSTORE_PASSWORD="sample-base64-pass"
keytool -genkeypair -noprompt -keystore /tmp/base64.keystore -alias "$ANDROID_KEY_ALIAS" \
  -keyalg RSA -keysize 2048 -validity 1 -dname "CN=nativescript-sdk-image base64" \
  -storepass "$ANDROID_KEYSTORE_PASSWORD"
ANDROID_KEYSTORE_BASE64="$(base64 -w 0 /tmp/base64.keystore)" \
  ns-build --format aab --output /tmp/base64 --skip-install
jarsigner -verify -verbose -certs /tmp/base64/app-release.aab | grep -m 1 "CN=nativescript-sdk-image base64"
test ! -e /tmp/base64/app-release.apk

# A wrong password has to stop before the build
if ANDROID_KEYSTORE_FILE=/tmp/base64.keystore ANDROID_KEYSTORE_PASSWORD=wrong ns-build --skip-install > /tmp/wrong.log 2>&1; then
  echo "ns-build accepted a wrong password" >&2
  exit 1
fi
grep "Can't open the key" /tmp/wrong.log
if grep -q "Building the" /tmp/wrong.log; then
  echo "ns-build started the build with a wrong password" >&2
  exit 1
fi

# A release build without a key store has to fail with a clear message
unset ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS
if ns-build --skip-install > /tmp/wrong.log 2>&1; then
  echo "ns-build built a release without a key store" >&2
  exit 1
fi
grep "A release build needs a key store" /tmp/wrong.log

# Debug build from the parent folder, which finds the project in the subfolder
cd "$HOME/app"
ns-build --debug --skip-install
"$apksigner" verify sample/dist/app-debug.apk
test ! -e sample/dist/app-debug.aab

# The project folder as argument, with a key store path and an output folder relative to
# the current folder. Files of an earlier build have to disappear from the output folder.
mkdir -p keys sample/out
cp /tmp/sample.keystore keys/
touch sample/out/app-release.aab
ANDROID_KEYSTORE_FILE=keys/sample.keystore ANDROID_KEYSTORE_PASSWORD="sample-store-pass" \
  ANDROID_KEY_ALIAS="upload" ANDROID_KEY_PASSWORD="sample-key-pass" \
  ns-build sample --format apk --output out --skip-install
"$apksigner" verify --print-certs sample/out/app-release.apk | grep "CN=nativescript-sdk-image test"
test ! -e sample/out/app-release.aab
rm -r keys

# The created files of all builds belong to the owner of the project
if find sample -not -user 1000 | grep .; then
  echo "ns-build left files of root in the project" >&2
  exit 1
fi

# Yarn 1, in a folder with a space in its name
cp -r "$HOME/app/sample" "/tmp/yarn app"
cd "/tmp/yarn app"
rm -rf node_modules platforms dist out package-lock.json
yarn install
ns-build --debug
"$apksigner" verify dist/app-debug.apk

# pnpm, which needs a flat node_modules folder for NativeScript
cp -r "$HOME/app/sample" /tmp/pnpm-sample
cd /tmp/pnpm-sample
rm -rf node_modules platforms dist package-lock.json
printf 'allowBuilds:\n  "@nativescript/core": true\n  "@parcel/watcher": true\n  core-js-pure: true\n' > pnpm-workspace.yaml
CI=true pnpm install
if ns-build --debug > /tmp/wrong.log 2>&1; then
  echo "ns-build accepted the isolated node linker of pnpm" >&2
  exit 1
fi
grep "pnpm uses the isolated node linker" /tmp/wrong.log
echo "nodeLinker: hoisted" >> pnpm-workspace.yaml
CI=true pnpm install
ns-build --debug
"$apksigner" verify dist/app-debug.apk

# Wrong input has to fail with a clear message
mkdir -p /tmp/empty

# Yarn with Plug'n'Play
mkdir -p /tmp/pnp
cp "$HOME/app/sample/package.json" "$HOME/app/sample/nativescript.config.ts" /tmp/pnp/
touch /tmp/pnp/yarn.lock /tmp/pnp/.pnp.cjs
cd /tmp/pnp
if ns-build --debug --skip-install > /tmp/wrong.log 2>&1; then
  echo "ns-build accepted Yarn Plug'n'Play" >&2
  exit 1
fi
grep "Yarn uses Plug'n'Play" /tmp/wrong.log

# More than one project
mkdir -p /tmp/multi/a /tmp/multi/b
touch /tmp/multi/a/nativescript.config.ts /tmp/multi/b/nativescript.config.js
cd /tmp/multi
if ns-build --debug > /tmp/wrong.log 2>&1; then
  echo "ns-build accepted two projects" >&2
  exit 1
fi
grep "Found more than one NativeScript project" /tmp/wrong.log
cd /tmp/empty
if ns-build --debug > /tmp/wrong.log 2>&1; then
  echo "ns-build accepted a folder without project" >&2
  exit 1
fi
grep "No NativeScript project" /tmp/wrong.log
if ns-build --format zip > /tmp/wrong.log 2>&1; then
  echo "ns-build accepted an unknown format" >&2
  exit 1
fi
grep "Unknown format: zip" /tmp/wrong.log
echo "Sample app built successfully"
