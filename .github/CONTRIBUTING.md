# Contributing

Thank you for your interest in contributing! Please follow the [code of conduct](CODE_OF_CONDUCT.md).

## Development setup

You need Docker, `make` and [ShellCheck](https://www.shellcheck.net). The image is built for `linux/amd64` and `linux/arm64`; `make build` builds the architecture of your machine. On an arm64 Linux host, install the x86_64 emulation first, see "Run it on arm64" in the [README](../README.md).

1. Fork and clone the repository
2. Create a branch from `master`
3. Check the shell scripts: `make lint`
4. Build the image and the sample app: `make test`

## Update the versions

1. Set `NATIVESCRIPT_VERSION` in the [Dockerfile](../Dockerfile) to the newest version from `npm view nativescript version`.
2. Set `NODE_VERSION` to the newest LTS version, and `NODE_CHECKSUM_AMD64` and `NODE_CHECKSUM_ARM64` to the `linux-x64.tar.gz` and `linux-arm64.tar.gz` values of `https://nodejs.org/dist/v<version>/SHASUMS256.txt`.
3. Check the Gradle and Android Gradle Plugin versions of the Android runtime: `npm view @nativescript/android version_info`. If Gradle needs another JDK, change `JAVA_HOME` in the Dockerfile.
4. Run `make test`. It fails if a build downloads SDK packages that are missing in the image; add them to the `sdkmanager` line of the Dockerfile.
5. Update the versions in `README.md` and `CHANGELOG.md`.

Dependabot updates the base image `mobiledevops/android-sdk-image` and the GitHub Actions.

## Pull requests

- Discuss larger changes in an issue first
- Add your change to `CHANGELOG.md` under `[Unreleased]`
- The shell scripts have to pass `make lint`
- The image has to build and pass `make test`

## Release

Maintainers push a Git tag with the NativeScript CLI version of the Dockerfile, for example `9.2.2`. The release workflow checks the tag, builds the image for amd64 and arm64 on native runners and publishes it with this tag and as `latest` to Docker Hub.
