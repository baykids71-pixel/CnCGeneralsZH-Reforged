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

After the iOS build is known to pass, open the repository's **Releases** page and choose **Draft a new release**. Create a new tag named `ios-v0.1.0` (or the next version), choose the `ios/port-bootstrap` target, then publish the release. The tag event starts Codemagic. Once the build succeeds, Codemagic uploads `ZeroHourReforged-iOS-unsigned.ipa` to that release. The workflow also handles a release that already exists and replaces an earlier IPA asset for the same tag. Use a new tag for each version.

## Important status

The first iOS build is an engineering milestone, not a promise that the game is playable yet. The current port still needs iOS-specific lifecycle handling, sandbox game-data import, and on-device testing. Unsigned IPA files also need a compatible signing method before iOS will install them.
