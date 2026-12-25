# Changelog

All notable changes to this project will be documented in this file.

The format follows [Keep a Changelog](https://keepachangelog.com/). The versions follow the NativeScript CLI version of the image.

## [Unreleased]

## [9.2.2] - 2026-12-25

### Added

- Image for `linux/amd64` and `linux/arm64`, based on `mobiledevops/android-sdk-image:37.0.0`
- NativeScript CLI 9.2.2, with usage and error reporting off
- Node.js 26.15.1 with npm, and Yarn and pnpm via Corepack 0.37.0
- JDK 21 as `JAVA_HOME`, and the Android platform 35 and build tools 35.0.1 and 36.0.0 that NativeScript builds use
- `ns-build` command that installs the dependencies, checks the signing key and builds the signed `.apk` and `.aab` files

[Unreleased]: https://github.com/MobileDevOps/nativescript-sdk-image/compare/9.2.2...HEAD
[9.2.2]: https://github.com/MobileDevOps/nativescript-sdk-image/releases/tag/9.2.2
