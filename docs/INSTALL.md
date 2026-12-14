# Installing Bolo

Bolo needs macOS 26 or later on an Apple silicon Mac.

1. Download `Bolo-<version>.dmg` from [Releases](https://github.com/akssmax/bolo/releases).
2. Open it and drag **Bolo** into **Applications**.
3. Open Bolo from Applications. The first time, macOS stops it (see below).

## First launch: "Bolo Not Opened"

Bolo is signed, but not notarised by Apple: notarisation needs a paid Apple Developer account, and Bolo is a free, open-source project. So the first time you open it, macOS shows a warning that it could not verify Bolo is free of malware.

To open it anyway:

1. In the warning, click **Done** (not **Move to Trash**).
2. Open **System Settings › Privacy & Security**.
3. Scroll down to **Security**. You'll see *"Bolo" was blocked to protect your Mac.* Click **Open Anyway**.
4. Confirm with your password or Touch ID, then click **Open Anyway** again.

You only do this once. Updates come through Bolo's own updater (menu-bar icon › **Check for Updates…**). They're signed with the same key, so you won't see the warning again.

Then Bolo asks for two permissions:

- **Microphone**, to hear you while you hold the key.
- **Accessibility**, to type the text into the app you're using. Turn Bolo on in System Settings › Privacy & Security › Accessibility.

Bolo keeps these permissions across updates, because every release is signed with the same certificate.

### For developers: skip the warning

If you'd rather not go through System Settings, remove the download's quarantine flag from the app. This affects only Bolo; your Gatekeeper settings stay as they are:

```bash
xattr -dr com.apple.quarantine /Applications/Bolo.app
```

## Checking a download

Each release lists the DMG's SHA-256. To compare:

```bash
shasum -a 256 ~/Downloads/Bolo-*.dmg
```

## Building from source

You need Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
cd app
xcodegen generate
xcodebuild -project Bolo.xcodeproj -scheme Bolo -derivedDataPath build build
open build/Build/Products/Debug/Bolo.app
```

Debug builds are ad-hoc signed, so macOS forgets Bolo's Accessibility permission after each rebuild. To keep it, create `app/Local.xcconfig` (git-ignored) with your own signing identity:

```
CODE_SIGN_IDENTITY = Apple Development
DEVELOPMENT_TEAM = <your team ID>
```

### Making a release DMG

```bash
app/scripts/make-signing-cert.sh   # once: creates the "Bolo Self-Signed" identity in your login keychain
app/scripts/release.sh 0.1.0       # builds, signs, packages dist/Bolo-0.1.0.dmg and updates dist/appcast.xml
```

`release.sh` uploads nothing. It needs the Sparkle EdDSA private key in your login keychain (run Sparkle's `generate_keys` once; it's in `app/build/SourcePackages/artifacts/sparkle/Sparkle/bin/`). Before the first public release, replace the placeholder:

- `BOLO_APPCAST_URL` in `app/project.yml` (`https://bolo.akshaysaini.xyz/appcast.xml`): where the app looks for updates.
- `DOWNLOAD_BASE` in `app/scripts/release.sh` (`https://github.com/akssmax/bolo/releases/download`): where the DMGs are hosted.

Releases are signed with a self-signed certificate. Keep the backup in `.secrets/` (git-ignored) safe: if you lose it, users have to grant permissions again after the next update.
