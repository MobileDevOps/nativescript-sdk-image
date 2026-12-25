![NativeScript Docker Image: build signed Android apps of NativeScript projects with one command](docs/images/social-preview.png)

# Docker image for NativeScript

[![Build](https://github.com/MobileDevOps/nativescript-sdk-image/actions/workflows/staging.yaml/badge.svg)](https://github.com/MobileDevOps/nativescript-sdk-image/actions/workflows/staging.yaml)
[![Docker image version](https://img.shields.io/docker/v/mobiledevops/nativescript-sdk-image?sort=semver&label=version)](https://hub.docker.com/r/mobiledevops/nativescript-sdk-image/tags)
[![Docker pulls](https://img.shields.io/docker/pulls/mobiledevops/nativescript-sdk-image)](https://hub.docker.com/r/mobiledevops/nativescript-sdk-image)
[![License: MIT](https://img.shields.io/github/license/MobileDevOps/nativescript-sdk-image)](LICENSE)

Build the Android app of your [NativeScript](https://nativescript.org) project in your CI pipeline, without installing the Android SDK, a JDK or Node.js. The image contains the NativeScript CLI, Node.js, the Android SDK and JDK 21, and creates the signed `.apk` and `.aab` files with one command.

It works with all NativeScript flavors (TypeScript, JavaScript, Angular, Vue, Svelte, React), with npm, Yarn and pnpm (with a flat `node_modules` folder), and on `linux/amd64` and `linux/arm64`.

## Quick start

Run this in the root folder of your NativeScript app, with your upload key store in `upload.keystore`:

```sh
docker run --rm \
  -v "$PWD:/home/mobiledevops/app" \
  -v /home/mobiledevops/app/node_modules \
  -e ANDROID_KEYSTORE_FILE=upload.keystore \
  -e ANDROID_KEYSTORE_PASSWORD -e ANDROID_KEY_ALIAS -e ANDROID_KEY_PASSWORD \
  mobiledevops/nativescript-sdk-image:9.2.2 \
  ns-build
```

You get a signed APK and an app bundle for Google Play:

```text
dist/app-release.apk
dist/app-release.aab
```

The second `-v` keeps the `node_modules` folder of the container in a temporary volume. Your own `node_modules` folder doesn't change, because it can contain programs that only run on your operating system.

For a debug APK without your key, run `ns-build --debug`.

### You don't have a NativeScript app yet?

Create one with the image:

```sh
docker run --rm -v "$PWD:/home/mobiledevops/app" \
  mobiledevops/nativescript-sdk-image:9.2.2 \
  ns create myapp --template @nativescript/template-blank-ts --appid com.example.myapp
```

Other templates: `@nativescript/template-blank-ng` (Angular), `-vue`, `-svelte` and `-react`.

### You don't have a key store yet?

Create an upload key once, and keep the file and the passwords safe:

```sh
keytool -genkeypair -keystore upload.keystore -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```

Don't commit the key store. Store it as a secret of your CI, base64 encoded: `base64 -w 0 upload.keystore` (on macOS `base64 -i upload.keystore`).

## Build your app with `ns-build`

`ns-build` runs all steps from the source code to the app:

1. Finds the NativeScript project: the current folder, or the only subfolder with a `nativescript.config.ts` or `.js` file
2. Installs the dependencies from your lock file with npm, Yarn or pnpm. In a monorepo, it finds the lock file in a parent folder.
3. Checks the key store, the alias and both passwords, so that a typo stops the build at once
4. Runs `ns build android` for each format and copies the files to `dist/`

| Command | Result |
|---|---|
| `ns-build` | Signed release APK and AAB |
| `ns-build --format aab` | Signed release AAB only |
| `ns-build --debug` | Debug APK, signed with the debug key of the container |

| Option | Description |
|---|---|
| `--release` | Builds a signed release. This is the default. |
| `--debug` | Builds a debug app, signed with the debug key of the container |
| `--format <format>` | `apk`, `aab` or `both`. Default: `both` for release builds, `apk` for debug builds |
| `--output <folder>` | Folder for the files, relative to the project. Default: `dist` |
| `--skip-install` | Doesn't install the dependencies |
| `<project folder>` | Builds the project in this folder, for example `apps/mobile` |
| `-- <arguments>` | Passes all further arguments to `ns build android`, for example `-- --env.production` or `-- --compileSdk 36` |
| `-h`, `--help` | Shows all options |

Before each build, `ns-build` deletes the files of an earlier build of the same type from the output folder, so that your CI doesn't upload an old app.

### Signing

Release builds read the key from these environment variables:

| Variable | Description |
|---|---|
| `ANDROID_KEYSTORE_FILE` | Path to the key store, relative to the current folder, or |
| `ANDROID_KEYSTORE_BASE64` | Content of the key store, base64 encoded. `ns-build` writes it to a temporary file, which it deletes after the build. It wins over `ANDROID_KEYSTORE_FILE`. |
| `ANDROID_KEYSTORE_PASSWORD` | Password of the key store |
| `ANDROID_KEY_ALIAS` | Alias of the key |
| `ANDROID_KEY_PASSWORD` | Password of the key. Default: the password of the key store, which is always the case for PKCS12 key stores |

The install scripts of your dependencies don't get the key store and the passwords. The NativeScript CLI passes the passwords to Gradle as command line arguments, so other processes on the same machine can see them while the build runs. Use CI runners that only run your own jobs for release builds.

You can also run every step yourself. `node`, `npm`, `yarn`, `pnpm` and `ns` work as usual in the image, for example `ns build android --release --aab --key-store-path …`.

## What's inside

| Component | Version |
|---|---|
| NativeScript CLI | 9.2.2 |
| Node.js | 26.15.1 LTS |
| npm | 11.21.3 |
| Yarn, pnpm | version of your app, via [Corepack](https://github.com/nodejs/corepack) 0.37.0 |
| JDK | 21 (`JAVA_HOME`), JDK 25 is also installed |
| Android SDK | platforms 35, 36, 36.1, 37.0 and 37.2, build tools 35.0.1, 36.0.0, 36.1.0 and 37.0.0 |
| Base image | [mobiledevops/android-sdk-image](https://hub.docker.com/r/mobiledevops/android-sdk-image):37.0.0, Ubuntu 26.04 LTS |

The Android runtime (`@nativescript/android`) and NativeScript itself are npm dependencies of your app, so the image doesn't contain them. If your `package.json` contains `nativescript`, the CLI uses that version. The build downloads Gradle and the Android libraries of your app; cache the Gradle folder in your CI to save time on the next build.

Usage and error reporting of the NativeScript CLI are off. The image has no Android emulator, so `NS_SKIP_ENV_CHECK=1` turns off the environment check of `ns build`, which would fail without it. Run `NS_SKIP_ENV_CHECK= ns doctor android` to see all checks.

### Tags

[Image tags](https://hub.docker.com/r/mobiledevops/nativescript-sdk-image/tags) follow the version of the NativeScript CLI. `latest` points to the most recent release. Use a version tag in your CI, so that a new release doesn't change your build.

## Use it in your CI

### GitHub Actions

Add the secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD` to your repository.

```yaml
# .github/workflows/build.yaml
name: Build

on: push

jobs:
  build:
    runs-on: ubuntu-latest
    container: mobiledevops/nativescript-sdk-image:9.2.2
    steps:
      - uses: actions/checkout@v7
      - run: ns-build
        env:
          ANDROID_KEYSTORE_BASE64: ${{ secrets.ANDROID_KEYSTORE_BASE64 }}
          ANDROID_KEYSTORE_PASSWORD: ${{ secrets.ANDROID_KEYSTORE_PASSWORD }}
          ANDROID_KEY_ALIAS: ${{ secrets.ANDROID_KEY_ALIAS }}
          ANDROID_KEY_PASSWORD: ${{ secrets.ANDROID_KEY_PASSWORD }}
      - uses: actions/upload-artifact@v7
        with:
          name: android
          path: dist/
```

[Running jobs in a container](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/run-jobs-in-a-container)

### GitLab CI/CD

Add the same variables as masked CI/CD variables.

```yaml
# .gitlab-ci.yml
image: mobiledevops/nativescript-sdk-image:9.2.2

stages:
  - build

release_build:
  stage: build
  script:
    - ns-build
  artifacts:
    paths:
      - dist/
```

[Docker executor](https://docs.gitlab.com/runner/executors/docker/)

### CircleCI

```yaml
# .circleci/config.yml
version: 2.1

jobs:
  build:
    docker:
      - image: mobiledevops/nativescript-sdk-image:9.2.2
    steps:
      - checkout
      - run:
          name: NativeScript build
          command: ns-build
      - store_artifacts:
          path: dist

workflows:
  build:
    jobs:
      - build
```

Set the signing variables in a [context](https://circleci.com/docs/guides/security/contexts/) or in the project settings.

[Docker execution environment](https://circleci.com/docs/guides/execution-managed/using-docker/)

## Run it on arm64

The image is available for `linux/amd64` and `linux/arm64`. Node.js, the JDK and Gradle run natively on arm64, but Google publishes `aapt2`, which compiles the Android resources, for x86_64 only. The arm64 image contains the libraries for it, but your host has to emulate x86_64:

- **Docker Desktop on a Mac:** works by default.
- **Linux on arm64**, for example the `ubuntu-24.04-arm` runners of GitHub: install the emulation once with

  ```sh
  docker run --privileged --rm tonistiigi/binfmt --install amd64
  ```

## Solve common problems

| Message | Solution |
|---|---|
| `No NativeScript project in …` | Run `ns-build` in the folder of your app, where `nativescript.config.ts` is, or add the folder: `ns-build apps/mobile` |
| `A release build needs a key store` | Set the [signing variables](#signing), or build a debug app with `ns-build --debug` |
| `Can't open the key "…" in the key store` | The alias or one of the passwords is wrong. For a PKCS12 key store, the password of the key is the password of the key store. |
| `pnpm uses the isolated node linker` | NativeScript needs a flat `node_modules` folder. Add `nodeLinker: hoisted` to `pnpm-workspace.yaml` (or `node-linker=hoisted` to `.npmrc`), run `pnpm install` and commit the changes. |
| `Yarn uses Plug'n'Play` | NativeScript needs a `node_modules` folder. Add `nodeLinker: node-modules` to `.yarnrc.yml`, run `yarn install` and commit the changes. |
| `ERR_PNPM_IGNORED_BUILDS` | pnpm asks you to allow the install scripts of your dependencies. Run `pnpm approve-builds` once and commit the changed file. |
| `npm ci` can only install packages when your `package.json` and `package-lock.json` are in sync | Run `npm install` and commit the changed `package-lock.json` |
| A build on arm64 Linux fails in a task that runs `aapt2` | Install the x86_64 emulation, see [Run it on arm64](#run-it-on-arm64) |

## Development

| Command | Description |
|---|---|
| `make build` | Builds the image |
| `make lint` | Checks the shell scripts with [ShellCheck](https://www.shellcheck.net) |
| `make test` | Builds the image and uses it to create and build a [sample app](test/run.sh) |
| `make run` | Opens a shell in the image |
| `make social-preview` | Renders the [image](docs/images/social-preview.html) at the top of this page with Google Chrome |

Every pull request builds and tests the image on amd64 and arm64. Pushing a Git tag publishes the image to Docker Hub.

Contributions are welcome. Please read the [contributing guide](.github/CONTRIBUTING.md) and the [code of conduct](.github/CODE_OF_CONDUCT.md) first. The [changelog](CHANGELOG.md) lists all changes.

## License

The files in this repository are under the [MIT](LICENSE) license.

The image contains the NativeScript CLI (Apache License 2.0), Node.js, OpenJDK and the Android SDK. The Android SDK is licensed under the [Android Software Development Kit License Agreement](https://developer.android.com/studio/terms); by using the image, you agree to these terms. This project is not affiliated with the NativeScript project, the OpenJS Foundation or Google. Android is a trademark of Google LLC.
