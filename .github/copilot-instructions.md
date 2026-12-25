# Copilot Instructions

## Project Overview

Docker image to build the Android apps of NativeScript projects in CI, published as `mobiledevops/nativescript-sdk-image` on Docker Hub for `linux/amd64` and `linux/arm64`. It is based on `mobiledevops/android-sdk-image` and adds Node.js, Corepack and the NativeScript CLI. `capacitor-sdk-image`, `react-native-sdk-image` and `maui-sdk-image` are sibling projects with the same structure.

The image contains the command `ns-build` (source: `bin/ns-build`). It finds the project, installs the dependencies with npm, Yarn or pnpm, runs `ns build android` and copies the signed `.apk` and `.aab` files to `dist/`.

## Conventions

- Pin every version. Verify downloads with a checksum.
- Release signing only through environment variables (`ANDROID_KEYSTORE_*`, `ANDROID_KEY_*`). Never write secrets into the repository or the build log.
- `JAVA_HOME` is JDK 21: Gradle 8.14 of the NativeScript Android runtime doesn't run on JDK 25 of the base image.
- `NS_SKIP_ENV_CHECK=1` is set, because the environment check fails without the Android emulator, which builds don't need.
- Don't install files that builds need into `$HOME`: GitHub Actions sets another `HOME` in job containers.
- `ns-build` gives files created as root back to the owner of the project folder.

## Testing

- `make lint` runs ShellCheck on the shell scripts
- `make test` builds the image, creates a sample app with `ns create` and builds signed release and debug apps, with npm and pnpm, and the error cases
- On arm64, `aapt2` runs through x86_64 emulation (Rosetta or binfmt)

## Important Context

- The Git tag of a release is the image tag and has to be the NativeScript CLI version (`make release-check`).
- The version numbers are repeated in `README.md`.
