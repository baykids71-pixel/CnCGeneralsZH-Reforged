# Codemagic: iOS unsigned IPA and GitHub Releases

## What this workflow does

- Pushes to `ios/port-bootstrap` start a development build.
- A successful branch build exposes the unsigned IPA in Codemagic Artifacts only.
- Creating a tag matching `ios-v*` starts a build and, after a successful build, uploads the IPA to a GitHub Release with the same tag.
- The IPA contains the app and the small development overlay only. It does not contain EA game archives or the optional high-resolution art.

## One-time Codemagic setup

1. Add the GitHub repository `baykids71-pixel/CnCGeneralsZH-Reforged` to Codemagic.
2. In the Codemagic app settings, open **Environment variables**.
3. Create an environment variable group named `github_credentials`. Inside it, add `GITHUB_TOKEN` and mark it as **Secret**. Use a GitHub fine-grained personal access token restricted to this repository with **Contents: Read and write** permission. Never commit the token to this repository or paste it into chat.
4. In the Codemagic app's **Webhooks** settings, create/update the GitHub webhook. Ensure tag creation and pushes are included.
5. In Codemagic, scan the `ios/port-bootstrap` branch for `codemagic.yaml`, then select workflow `ios-dev-ipa`.

## Build and release

A push to `ios/port-bootstrap` runs a build and stores the IPA as a Codemagic artifact. It does not publish a GitHub Release.

After the iOS build is known to pass, create a version tag on the branch:

```sh
git tag ios-v0.1.0
git push origin ios-v0.1.0
```

Codemagic builds that tag and uploads `ZeroHourReforged-iOS-unsigned.ipa` to the GitHub Release `ios-v0.1.0`. Use a new tag for each release; GitHub does not allow reusing an existing release tag.

## Important status

The first iOS build is an engineering milestone, not a promise that the game is playable yet. The current port still needs iOS-specific lifecycle handling, sandbox game-data import, and on-device testing. Unsigned IPA files also need a compatible signing method before iOS will install them.
