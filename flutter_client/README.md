# M3U TV - Flutter Client

Flutter app for M3U TV targeting Android TV, iOS, macOS, Linux, Windows, and Apple TV (tvOS).

## Quick start

```bash
cd flutter_client
flutter pub get
flutter run
```

## Quality gates

Run these from `flutter_client/` before every PR:

```bash
dart format lib test
flutter analyze lib test
flutter test
```

Scope `format`/`analyze` to `lib test` rather than `.` - if you've run an iOS/macOS build locally, `ios/build/` and `macos/build/` contain vendored SPM checkouts (e.g. `firebase_messaging`) with their own `pubspec.yaml`, which the analyzer treats as separate projects to fully lint/type-check. `analyzer.exclude` globs can't suppress this once a directory has its own `pubspec.yaml`, so directory scoping is the only reliable fix.

## Platform commands

### Android / Android TV

```bash
flutter run                       # debug on connected device/emulator
flutter build apk --debug         # debug APK for sideload QA
```

### iOS / iPadOS

```bash
flutter run                       # debug on simulator or device
flutter build ios --no-codesign   # CI smoke build
```

iOS and macOS resolve every plugin (and mpv-build) through Swift Package Manager - there is no Podfile and no `pod install` step. If a build fails resolving packages after an old CocoaPods-era checkout, make sure `FLUTTER_SWIFT_PACKAGE_MANAGER` isn't set to `false` in your shell and that `flutter config` doesn't show `--no-enable-swift-package-manager`, then run `flutter clean && flutter pub get`. tvOS is separate: `flutter-tvos` still runs `pod install` in `tvos/` for its podspec-only plugins (see below).

If a build fails with `Package product '<plugin>' requires minimum platform version X ... but this target supports Y` (Firebase has done this before), a plugin raised its minimum above ours. Flutter generates `FlutterGeneratedPluginSwiftPackage` at its own minimum (iOS 15.0 / macOS 12.0) and only raises it to match the Runner project's deployment target. Fix it by raising `IPHONEOS_DEPLOYMENT_TARGET` (iOS) or `MACOSX_DEPLOYMENT_TARGET` (macOS) in the Runner project for every build configuration. The next `flutter build` raises the generated package to match. Don't disable SPM to get around it: there's no Podfile to fall back to anymore.

### Web (experimental)

```bash
scripts/fetch-web-assets.sh       # once, and again after bumping drift, sqlite3 or M3U Web
flutter run -d chrome --wasm      # add --release for realistic performance
flutter build web --wasm
```

The script downloads `web/drift_worker.js` and `web/sqlite3.wasm` (drift's prebuilt worker and SQLite compiled to WebAssembly) at the versions in `pubspec.lock`. They're gitignored, and the catalog database can't start without them. Sign in on the Settings screen's **Sign In** tab: QR pairing and playback don't work on the web yet.

### macOS / Linux / Windows

```bash
flutter run -d macos
flutter run -d linux
flutter run -d windows
```

### Apple TV (tvOS)

tvOS builds require the [flutter-tvos CLI](https://github.com/fluttertv/flutter-tvos). See the [tvOS setup section in the root README](../README.md#apple-tv-tvos) for one-time install instructions.

Once installed:

```bash
flutter-tvos devices              # list available Apple TV simulators
flutter-tvos run -d <device-id>   # run on simulator (hot reload works)
flutter-tvos build tvos --simulator --debug   # build only
```

#### Updating a ported plugin (`packages/*_tvos`)

`packages/flutter_secure_storage_tvos` and `packages/sqflite_tvos` are manual tvOS ports of upstream iOS/macOS plugin implementations, generated with `flutter-tvos plugin port`. Pub has no idea these forks exist, so bumping the upstream package (`flutter_secure_storage_darwin`, `sqflite_darwin`, ...) in `pubspec.yaml` never updates the fork automatically - `test/release/tvos_port_drift_test.dart` exists to catch that drift and fail CI when it happens. (`wakelock_plus` no longer needs a `_tvos` fork - upstream added native tvOS support directly in 1.8.0.)

To re-port after that test fails, run `plugin port` against the **upstream** iOS/macOS package - not the existing `_tvos` fork itself:

```bash
flutter-tvos plugin port --from-pub sqflite_darwin
```

Passing the fork's own name fails, since it already targets tvOS and there's nothing left to port from it:

```
flutter-tvos plugin port --from-pub sqflite_tvos
sqflite_tvos already targets tvOS. Pass an iOS or macOS plugin instead.
```

Each fork's `PORTING_REPORT.md` records which upstream package and version it came from (see the `Source:` line) - use that to know which package name to pass. After porting:

1. Diff the freshly generated output against `packages/<name>_tvos/` and merge in the native changes by hand - the porter regenerates from scratch, so any prior manual fixes listed under that package's `PORTING_REPORT.md` "Manual review items" may need to be reapplied.
2. Update `packages/<name>_tvos/PORTING_REPORT.md`'s `Source:` line to the new upstream version.
3. Bump `packages/<name>_tvos/pubspec.yaml`'s version and add a `CHANGELOG.md` entry.
4. Run `flutter test test/release/tvos_port_drift_test.dart` to confirm the fork is back in sync.

#### Plugins that add tvOS support upstream instead (no fork needed)

Some plugins (e.g. `wakelock_plus` >= 1.8.0) add tvOS support directly to their existing `ios/*.podspec` (`s.tvos.deployment_target`) rather than shipping a separate `tvos/` folder. `tvos/Podfile` links these straight from the plugin's `ios/` directory instead of requiring a `_tvos` fork - `flutter-tvos`'s own Podfile template (as of 1.11.3) does not yet handle this pattern, so this project's `Podfile` does it by hand, including a locally-generated placeholder `Flutter` pod (mirroring `flutter_install_ios_engine_pod` in Flutter's `podhelper.rb`) and a `FRAMEWORK_SEARCH_PATHS` override in `post_install`, since the upstream podspec was never adapted to skip `s.dependency 'Flutter'` the way a real port does. If `pod install` for tvOS ever fails with `Module 'Flutter' not found` or `Module '<plugin>' not found` again, check whether a plugin newly declares `tvos:` in its `pubspec.yaml`'s `plugin.platforms` without a matching `tvos/` folder - it needs this fallback path, not a fork.

## Release builds

Release builds work with no extra setup — the app ships with a built-in public Trakt
client id. See the [Trakt setup](#trakt-setup) note at the end of this section if
you're maintaining a fork and want to use your own client id instead.

`scripts/build-release.sh` runs the steps below for you. Pass platforms (`android`, `ios`, `tvos`, `macos`, `linux`, `windows` or `all`), or run it with none to pick from a menu of what the current machine can build. Artifacts land in `build/release/v<version>/` with the GitHub Release file names. `--upload` sends Apple builds to App Store Connect (needs `ASC_API_KEY_ID`, `ASC_API_ISSUER_ID` and the `.p8` key in `~/.appstoreconnect/private_keys/`; otherwise it offers them to Transporter). Apple builds that aren't uploaded are offered to Transporter in a single prompt after every platform finishes, so an `all` run doesn't stop between builds, and `--xcode` stops after archiving and opens the archive in Xcode's Organizer. Run `./scripts/build-release.sh --help` for every option.

### Android TV / Android (release APK / App Bundle)

```bash
# App Bundle (Play Store / sideload)
flutter build appbundle --release

# APK (direct sideload)
flutter build apk --release
```

`release.yml` builds iOS and tvOS on every tag push too, but only as **unsigned** sideload artifacts attached to the GitHub Release (see `build-ios`/`build-tvos` jobs) - it does not submit to App Store Connect. Actual App Store/TestFlight submission for iOS and tvOS is a manual step you run locally, below.

### iOS (manual App Store submission)

Build, archive, and export in one step from the CLI:

```bash
flutter build ipa --release \
  --export-options-plist=ios/ExportOptions.plist
```

(If you're overriding `TRAKT_CLIENT_ID` for a fork, note that `--dart-define` values are baked into `ios/Flutter/Generated.xcconfig` only as a side effect of a CLI `flutter build`/`flutter run` - if you skip straight to Xcode's **Archive** action without running one first, the archive silently ships without your override (whatever was last written to that file, possibly nothing).)

This produces `build/ios/ipa/Runner.ipa` - upload it with [Transporter](https://apps.apple.com/app/transporter/id1450874784) or `xcrun altool --upload-app`.

Prefer Xcode's Organizer instead? Run the `flutter build ipa` command above first (so the defines are baked in and the archive already exists at `build/ios/archive/Runner.xcarchive`), then open it in Xcode and **Distribute App → App Store Connect**. Do not archive directly from a bare Xcode session that skipped the CLI step.

`ios/ExportOptions.plist` (method `app-store-connect`, your Team ID) is checked into the repo. Use `app-store-connect`, not the older `app-store` value - Xcode 26 treats it as deprecated and `flutter build ipa`'s IPA-export step fails silently on it (`xcodebuild -exportArchive` alone still works either way, but the wrapper doesn't).

### Apple TV / tvOS (manual App Store submission)

This project signs the tvOS target **Manually**, pinned to the `M3U TV (tvOS)` distribution profile (Signing & Capabilities in Xcode) - that's the config that has actually produced working App Store submissions. `flutter-tvos build tvos --release`, however, always forces `CODE_SIGN_STYLE=Automatic` on the `xcodebuild` invocation it runs internally, with no way to opt out - so running it end-to-end **will fail** with `Runner has conflicting provisioning settings`, unrelated to whether your Apple ID is signed into Xcode.

Run it anyway, for one reason only: the Dart AOT compile step completes and writes `tvos/Flutter/App.framework` to disk *before* that incompatible `xcodebuild` call runs, so the framework comes out correct even though the command as a whole reports failure:

```bash
flutter-tvos build tvos --release
```

Ignore the failure output. A fresh `tvos/Flutter/App.framework` with the Trakt client id compiled in is what you need, and it's already there. Then open `tvos/Runner.xcworkspace` in Xcode and **Product → Archive → Distribute App**, exactly as before; the project's own "Embed App.framework" build phase picks up the file that's already on disk and doesn't re-run flutter-tvos itself, so the Manual-signing Archive path is untouched by any of this.

If you'd rather not rely on flutter-tvos's `build tvos` reporting a "failure" that isn't one, the fully-CLI archive/export path also works once you're archiving (not just building):

```bash
xcodebuild archive \
  -workspace tvos/Runner.xcworkspace -scheme Runner \
  -sdk appletvos -configuration Release \
  -archivePath build/Runner.xcarchive \
  -allowProvisioningUpdates

xcodebuild -exportArchive \
  -archivePath build/Runner.xcarchive \
  -exportOptionsPlist tvos/ExportOptions.plist \
  -exportPath build/export
```

Upload `build/export/Runner.ipa` the same way as iOS. `tvos/ExportOptions.plist` is checked into the repo alongside the iOS one.

If a plain `xcodebuild archive`/`-allowProvisioningUpdates` run (not `flutter-tvos build`) ever reports `Communication with Apple failed: Your team has no devices...`, that's not really about registering a device - `flutter-tvos` (and a bare `xcodebuild` invocation with no `DEVELOPMENT_TEAM` build setting) resolves the team from whichever certificate your local keychain happens to surface first, which can be a different team than this project's. Pass the right one explicitly and it goes away:

```bash
export DEVELOPMENT_TEAM=5AMT94T836   # this project's team ID
```

> **Run `flutter-tvos run -d <simulator-id>` at least once before opening Xcode for simulator debugging.** `flutter-tvos` swaps the entire `Flutter.xcframework` per build mode/environment (debug/release × device/simulator); a stale one left over from a prior release build breaks simulator runs in Xcode with a "no library for this platform" error. `flutter-tvos build tvos --release` (used above to bake in dart-defines) doesn't fix this itself - its own `xcodebuild` step always fails against this project's Manual-signing config, so it never gets to regenerate the simulator slice. If you need to go back to simulator debugging afterward, run `flutter-tvos run -d <simulator-id>` again to restore it. See the [tvOS setup section in the root README](../README.md#apple-tv-tvos) for one-time install instructions. Likewise, never run `pod install` by hand in `tvos/` - it reads the plugin list from `.flutter-plugins-dependencies`, which is only populated correctly as a side effect of `flutter-tvos build`/`run`; running `pod install` standalone (before that list is populated) silently strips tvOS-only pods like `sqflite_tvos` from `Podfile.lock`. If pods look wrong, re-run `flutter-tvos build tvos`/`run` - don't call `pod install` directly.

### macOS

macOS ships two ways: a notarized DMG on the GitHub Release, and the Mac App Store. Apple allows both for the same app. They are separate builds, signed with different certificates, so never upload the DMG build to App Store Connect and never attach the App Store build to a GitHub Release.

| | GitHub DMG | Mac App Store |
|---|---|---|
| Built by | CI (`build-macos` job) | You, locally |
| Certificate | Developer ID Application | Apple Distribution + Mac Installer Distribution |
| Output | notarized, stapled `.dmg` | signed `.pkg` |

#### GitHub DMG (CI)

Every `v*.*.*` tag push runs the `build-macos` job in `.github/workflows/release.yml` end-to-end: release build, code-sign with the Developer ID Application certificate, notarize via `notarytool`, staple the ticket, and publish the DMG to the GitHub Release. Nothing to do by hand.

To build a local macOS release for testing only (not signed or notarized, so not distributable):

```bash
flutter build macos --release
```

#### Mac App Store (manual App Store submission)

One-time setup:

- macOS uses the same bundle ID as iOS and tvOS (`dev.sparkison.tv`), so it is not a new app. In App Store Connect, open the existing M3U TV app and add the **macOS** platform. It becomes a Universal Purchase alongside iOS/tvOS, with its own macOS version, screenshots and review.
- Be signed into Xcode with the team account (Xcode > Settings > Accounts). The first export with `-allowProvisioningUpdates` creates the Apple Distribution and Mac Installer Distribution certificates and the Mac App Store provisioning profile for you.

Build, archive and export:

1. Compile Dart. This writes any --dart-define values into
```bash
flutter build macos --release
```

2. Archive (signs with the project's Automatic Release signing)
```bash
xcodebuild archive \
  -workspace macos/Runner.xcworkspace -scheme Runner \
  -configuration Release \
  -archivePath build/macos/Runner.xcarchive \
  -allowProvisioningUpdates
```

3. Export a signed installer package for App Store Connect
```bash
xcodebuild -exportArchive \
  -archivePath build/macos/Runner.xcarchive \
  -exportOptionsPlist macos/ExportOptions.plist \
  -exportPath build/macos/export \
  -allowProvisioningUpdates
```

This produces `build/macos/export/M3U TV.pkg` - upload it with [Transporter](https://apps.apple.com/app/transporter/id1450874784), same as the iOS `.ipa`.

Prefer Xcode's Organizer instead? Run steps 1 and 2, then open `build/macos/Runner.xcarchive` in Xcode and **Distribute App > App Store Connect**. As with iOS, don't archive from a bare Xcode session that skipped step 1, or the archive ships with whatever `--dart-define` values were last written to `macos/Flutter/ephemeral/` (possibly none).

`macos/ExportOptions.plist` (method `app-store-connect`, your Team ID) is checked into the repo alongside the iOS and tvOS ones.

Things to know before submitting:

- **Build number:** App Store Connect rejects an upload whose build number isn't higher than the last macOS upload. It comes from the `+N` in `pubspec.yaml`'s `version:`, same as iOS/tvOS.
- **Sandbox:** the App Store requires the App Sandbox. `macos/Runner/Release.entitlements` already enables it (the DMG ships sandboxed too), so a sandbox problem would already show up in the DMG.
- **Entitlements review:** `Release.entitlements` also carries `com.apple.security.cs.allow-jit` and `com.apple.security.cs.disable-executable-page-protection`. If review asks why, they are there for the bundled libmpv. If a store build plays fine without `disable-executable-page-protection`, dropping it removes a likely review question.
- **No GitHub mentions:** keep the macOS App Store description, What's New text and screenshots free of links to GitHub or the DMG.

### Linux

```bash
linux/packaging/build-linux-release.sh
```

That's the same script CI and the release workflow run. It needs an **Ubuntu 24.04 x86_64** host with:

```bash
sudo apt-get install clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev \
  libwayland-dev libegl-dev libsecret-1-dev libjsoncpp-dev libx11-dev libxi-dev \
  gsettings-desktop-schemas zstd imagemagick zsync desktop-file-utils \
  libmujs3 liblua5.2-0 libdisplay-info1 libva-wayland2 dconf-gsettings-backend \
  flatpak flatpak-builder
flatpak remote-add --user --if-not-exists flathub https://flathub.org/repo/flathub.flatpakrepo
flatpak install --user flathub org.freedesktop.Platform//25.08 org.freedesktop.Sdk//25.08
```

It downloads the pinned libmpv from `mpv-build.lock.json` (FFmpeg, libplacebo, dav1d and libass are compiled into it), builds against it, then makes the bundle portable and cuts every package from that one tree into `build/linux-release/`:

| Package | Notes |
|---|---|
| `m3u-tv-v<version>-linux.zip` | Portable. Unzip and run `./m3u-tv.sh` (not `m3u_tv` directly). |
| `m3u-tv-v<version>-linux-x86_64.AppImage` | Gear Lever and AppImageUpdate find updates from GitHub Releases. For hosts without FUSE: `--appimage-extract-and-run`. |
| `m3u-tv-v<version>-linux-amd64.deb` | Installs to `/opt/m3u-tv`, launches as `m3u-tv`. Debian 13+ / Ubuntu 24.04+. |
| `m3u-tv-v<version>-linux-x86_64.flatpak` | `flatpak install --user <file>`. Uses the Freedesktop 25.08 runtime from Flathub. Keeps its own data under `~/.var/app/dev.sparkison.tv`. |

Pass `--formats zip,appimage` (any subset of `zip,appimage,deb,flatpak`) to build fewer packages, and `--skip-build` to repackage an existing release build. `scripts/build-release.sh linux` calls it too, and only builds the Flatpak when `flatpak-builder` is installed.

How the bundle stays portable:

- **What ships:** `linux/packaging/bundle-libs.sh` copies every library the app and libmpv need, plus the GTK/GIO modules and GSettings schemas GTK loads at runtime.
- **What comes from the host:** the libraries in `linux/packaging/host-libraries.txt` - glibc, the C++ runtime, GPU/VA-API/VDPAU/Vulkan, Wayland/X11, ALSA and fontconfig/freetype. These have to match the running driver, compositor and font setup, so hardware decoding uses the system's own drivers on every distro.
- **Launcher:** `m3u-tv.sh` points the loader and GTK at the bundle. Programs the app opens, such as the browser for sign-in links, get the user's original environment back through `lib/host-launch.sh`.
- **Checks:** `linux/packaging/check-bundle.py` fails the build if any dependency is missing, or loads from the host without being on that list, or if the Wayland video plane wasn't compiled in. It also plays a sample through the bundled libmpv. The `.deb`'s `Depends` is generated from the same check.

Requirements: x86_64 with **glibc 2.39 or newer** (the build host's), plus the usual desktop graphics and audio libraries. A plain `flutter build linux --release` still works for development and uses the system libmpv.

### Windows

```bash
flutter build windows --release
```

Two Windows artifacts are published per release, with different trust models (see issue #118):

- **`m3u-tv-vX.Y.Z-windows.zip`** - a portable, unsigned build (the same one produced by the command above, from `build-windows` in `.github/workflows/release.yml`). Windows SmartScreen will show an "unrecognized publisher" warning on first run since there's no Authenticode signature - this is expected, not a bug. No code-signing certificate is purchased or held for this artifact.
- **`m3u-tv-vX.Y.Z-windows.msix`** (built locally with `dart run msix:create`) - the Microsoft Store submission package. Microsoft Partner Center signs this package at ingestion using its own certificate (`store: true` in `msix_config` in `pubspec.yaml` - see the comment there), so an app installed from the Store gets a trusted, SmartScreen-clean install with none of the above warning. This is the recommended install path for users who want a signed build; the `.msix` in the GitHub Release itself is not independently trusted until it goes through the Store (it can be sideloaded for testing with Developer Mode, but that doesn't carry Partner Center's signature).

We deliberately do not Authenticode-sign the raw `.zip`/`.exe` - that would require purchasing and rotating a separate code-signing certificate (traditional Authenticode cert or Azure Trusted Signing) for an artifact that duplicates what the Store MSIX already covers. If that changes, update this section and the CI job together.

## Updating icons and splash screens

All platform icons and splash screens are generated from the SVG source at `../logo.svg`.
Do not hand-edit the generated PNGs - run the script instead.

### Prerequisites

```bash
brew install librsvg imagemagick
```

### Run the generator

```bash
bash scripts/setup-icons.sh
```

This script:
1. Renders `logo.svg` → transparent PNGs at the required sizes
2. Builds `assets/icons/icon.png` (opaque, for iOS/macOS/Windows) and `adaptive-icon.png` / `splash-icon.png` (transparent)
3. Runs `dart run flutter_launcher_icons` - Android, iOS, macOS, Web, Windows, Linux
4. Runs `dart run flutter_native_splash:create` - Android + iOS splash screens
5. Generates the **tvOS layered icons** (Back / Middle / Front layers for the parallax effect) and the **Top Shelf image** - these are not covered by `flutter_launcher_icons`

After running, rebuild the tvOS target in Xcode to pick up the refreshed icons.

### tvOS icon sizes (for reference)

| Asset | Size |
|---|---|
| App Icon - Large (focused) | 1280 × 768 px per layer |
| App Icon - Small (home shelf) | 400 × 240 px (1x), 800 × 480 px (2x) per layer |
| Top Shelf Image | 2320 × 720 px (Wide) |

## Generating store screenshots

Store-ready screenshots and marketing assets are generated from the source images in `screenshots/app-screenshots/` and the SVG logo at `../logo.svg`. Do not hand-edit the output files - run the script instead.

### Prerequisites

```bash
brew install imagemagick librsvg
```

### Run the generator

```bash
bash scripts/generate-screenshots.sh
```

Output is written to `screenshots/store/` with the following structure:

| Platform | Directory | Notes |
|---|---|---|
| Apple tvOS | `apple/tvos/1920x1080/` | Required for all submissions |
| Apple tvOS 4K | `apple/tvos/3840x2160/` | Optional - copied from source |
| Apple iPhone 6.7" | `apple/ios/6.7in-1290x2796/` | Required for iPhone 14+/15+ |
| Apple iPhone 6.5" | `apple/ios/6.5in-1242x2688/` | Required for older iPhones |
| Apple iPhone 5.5" | `apple/ios/5.5in-1242x2208/` | Optional legacy device class |
| Apple macOS | `apple/macos/1440x900/` | |
| Android TV | `google/android-tv/1920x1080/` | Required |
| Android TV (legacy) | `google/android-tv/1280x720/` | Optional |
| Android Phone | `google/android-phone/1080x2340/` | |
| Google Play Feature Graphic | `google/android-feature-graphic/feature-graphic.png` | Required - single 1024 × 500 image |
| Android TV Banner | `google/android-tv-banner/tv-banner.png` | Required for TV listing - 1280 × 720 |

The feature graphic and TV banner are generated from `../logo.svg` on the app's diagonal gradient background (`#1a1528` → `#09090b`) rather than from screenshots.

### Source image conventions

Apple listings use their own source sets, so Apple-specific screenshots stay out of every other store. The generic sets also feed the docs sliders and metadata cards.

| Filename pattern | Used for |
|---|---|
| `tvos*.png` | tvOS screenshots (source: 1920 × 1080 or 3840 × 2160) |
| `ios*.png` | iPhone screenshots (source: 1206 × 2622) |
| `ipados*.png` | iPad screenshots (source: 1668 × 2420) |
| `duo*.png` | iPhone Duo screenshots (source: a Duo simulator capture, inner 2007 × 2853 or outer 1398 × 2034, portrait or landscape; each capture goes to its own display's folder, other sizes are resized into both) |
| `macos*.png` | Mac App Store screenshots (source: a Cmd+Shift+5 window capture, window sized close to 16:10) |
| `tv*.png` | Android TV screenshots (source: 1920 × 1080 or 3840 × 2160) |
| `mobile*.png` | Android Phone screenshots (source: 1206 × 2622) |
| `tablet*.png` | Android Tablet screenshots (source: 1668 × 2420) |
| `desktop*.png` | Generic desktop set for the docs (source: 1712 × 1115); macOS falls back to it |

Only `<prefix><number>.png` matches, so `tv*` never picks up `tvos*` files. If an Apple set has no files, the generator falls back to its generic set (`tvos` → `tv`, `ios` → `mobile`, `ipados` → `tablet`, `macos` → `desktop`). `duo` has no fallback (the phone sets are too tall to crop to the Duo's ratio), so the Duo step is skipped until `duo*.png` files exist. Each run clears the PNGs it previously generated in its output folders, so renamed or removed sources don't linger. Mac screenshots (`macos*`, or `desktop*` as the fallback) are expected to be window captures: the generator crops off the transparent drop-shadow margin and the 1px window outline, fills the rounded corners with the window's edge colour, and writes an opaque PNG with no alpha channel, which App Store Connect requires.

## Trakt setup

Trakt uses a public client id for device authorization in this app. The app ships with a default client id built in, so Trakt scrobbling works out of the box with no `--dart-define` needed. A client id is not a secret — it's sent as the `trakt-api-key` header on every API request, the same way it's visible to anyone who inspects the built app.

To use your own registered app instead of the built-in default:

1. Register an app at <https://trakt.tv/oauth/applications>
   - Redirect URI: `urn:ietf:wg:oauth:2.0:oob`
   - Scopes: `/scrobble` only
2. Add to your shell profile (`~/.zshrc` or `~/.zprofile`):
   ```bash
   export TRAKT_CLIENT_ID="your_client_id"
   ```
3. Re-source your profile: `source ~/.zshrc`
4. Pass the define on every `flutter run` / `flutter build`:
   ```bash
   flutter run \
     --dart-define=TRAKT_CLIENT_ID=$TRAKT_CLIENT_ID \
     -d <device-id>
   ```

`.github/workflows/release.yml` does not pass `TRAKT_CLIENT_ID` at all — release builds use the built-in default. If you fork this repo and want your CI to build with your own app instead, add `TRAKT_CLIENT_ID` as a repository secret and add the define back to the relevant `flutter build`/`flutter-tvos build` steps:

```yaml
--dart-define=TRAKT_CLIENT_ID=${{ secrets.TRAKT_CLIENT_ID }}
```

## Simkl setup

Simkl uses a public client id for its device login. The app ships with a default client id built in, so no setup is needed. To use your own registered app instead:

1. Register an app at <https://simkl.com/settings/developer/> with the client type "TV, devices & command line". Don't ship a client secret: device login doesn't need one.
2. Pass the client id on every `flutter run` / `flutter build`:
   ```bash
   flutter run --dart-define=SIMKL_CLIENT_ID=your_client_id -d <device-id>
   ```

## Deep links

The app registers the `m3utv` URL scheme on tvOS, iOS and Android. A play link opens the app and starts playback, using the ids the Xtream API returns:

| Link | Result |
| --- | --- |
| `m3utv://play?type=live&stream_id=16777` | Plays the live channel |
| `m3utv://play?type=vod&stream_id=42` | Plays the movie (with the resume prompt when progress exists) |
| `m3utv://play?type=series&stream_id=7` | Opens the series details (`series_id` works too) |
| `m3utv://play?url=<encoded stream URL>` | Plays the live channel or movie an Xtream stream URL (`/live/user/pass/16777.m3u8`) points to |
| `m3utv://multiview?name=Sunday%20Football` | Opens the saved multiview with that name (any case) |
| `m3utv://multiview?stream_ids=101,102,103` | Opens these live channels in the Multiview grid (up to 9) |

`type` defaults to `live`. The id must exist in the active playlist, otherwise the app shows a "Couldn't open link" toast. Native code hands the URL to Dart over the `m3u_tv/deep_link` channel (`lib/services/deep_link_service.dart`), and `AppShell` resolves it against the catalog.

`url` is for senders that only know the stream's address. The app takes the stream id out of it and plays that item from the active playlist; it never opens the address itself. The link then carries the playlist's username and password, so prefer `stream_id` where you can.

Test commands:

```bash
adb shell am start -a android.intent.action.VIEW -d "m3utv://play?type=live\&stream_id=16777"
xcrun simctl openurl booted "m3utv://play?type=live&stream_id=16777"
```

Home Assistant (Apple TV integration):

```yaml
action: media_player.play_media
target:
  entity_id: media_player.apple_tv
data:
  media_content_type: url
  media_content_id: "m3utv://play?type=live&stream_id=16777"
```

Open a saved multiview every Sunday at noon:

```yaml
alias: Sunday Football multiview
triggers:
  - trigger: time
    at: "12:00:00"
conditions:
  - condition: time
    weekday: [sun]
actions:
  - action: media_player.play_media
    target:
      entity_id: media_player.apple_tv
    data:
      media_content_type: url
      media_content_id: "m3utv://multiview?name=Sunday%20Football"
```

## Developer dart-defines

These compile-time flags are for local development and debugging. Pass them via `--dart-define` - they default to off and are never required for normal builds.

| Flag | Default | Purpose |
|---|---|---|
| `TRAKT_CLIENT_ID` | built-in app client id | Overrides the default Trakt API client ID. See [Trakt setup](#trakt-setup). |
| `SIMKL_CLIENT_ID` | built-in app client id | Overrides the default Simkl client ID. See [Simkl setup](#simkl-setup). |
| `M3U_TV_SHOW_PLAYBACK_DIAGNOSTICS` | `false` | Renders the in-player backend diagnostics panel and fallback reason badge. Useful when debugging playback fallback behaviour. |

Example enabling diagnostics on a debug run:

```bash
flutter run -d <device-id>
```

## Project structure

```
lib/
  app/            App shell, device type detection
  features/       Screen-level widgets (live_tv, vod, series, player, …)
  l10n/           ARB source files + generated AppLocalizations
  navigation/     Router, route names, PlayerArgs
  playback/       Platform playback adapters and orchestrator
  providers/      Riverpod providers (app_providers.dart - single source of truth)
  services/       Domain models, Xtream API, EPG, AppStateController
  shared/         Reusable UI widgets
tvos/             Apple TV (tvOS) Xcode runner
ios/              iOS Xcode runner
android/          Android Gradle project
packages/         Local Flutter packages (flutter_secure_storage_tvos, …)
test/             Unit and widget tests
```

## State architecture

State is managed with **Riverpod 2**. The key split:

| Concern | Who handles it |
|---|---|
| Reactive data reads (channels, isConfigured, etc.) | Riverpod providers in `lib/providers/app_providers.dart` |
| Business logic / mutations (connect, disconnect, etc.) | `AppStateController` - called via callbacks passed from `AppShell` |
| Service instances (EPG, favorites, etc.) | `AppStateController` owns them; providers expose stable refs via `ref.read` |

**The rule:** feature screens extend `ConsumerStatefulWidget` and read all display data via `ref.watch(someProvider)`. They never hold or accept an `AppStateController` reference. Actions arrive as typed callbacks in the constructor.

See `CLAUDE.md` for the full provider list and the test pattern.

## Localization

The app is fully localized using Flutter `gen_l10n`. Supported languages: **English** (`en`), **German** (`de`), **Spanish** (`es`), **French** (`fr`), **Simplified Chinese** (`zh`). Users can override the system language in Settings → Language.

### Adding or updating strings

1. Edit `lib/l10n/app_en.arb` (source of truth) - add the new key and English value.
2. Add the translated key to all other ARB files (`app_de.arb`, `app_es.arb`, `app_fr.arb`, `app_zh.arb`).
3. Regenerate:
   ```bash
   flutter gen-l10n
   ```
4. Use `AppLocalizations.of(context).<key>` in your widget. Never hard-code user-visible strings in widget trees.

### Adding a new language

1. Create `lib/l10n/app_<locale>.arb` with all keys from `app_en.arb` translated.
2. Add `Locale('<locale>')` to `supportedLocales` in `l10n.yaml`.
3. Run `flutter gen-l10n`.
4. Add a language chip to the picker in `settings_screen.dart`.

### Tests

Every `MaterialApp` that renders a localized widget must include:

```dart
localizationsDelegates: AppLocalizations.localizationsDelegates,
supportedLocales: AppLocalizations.supportedLocales,
```

## Android release notes

See [../docs/release/platform-release-matrix.md](../docs/release/platform-release-matrix.md) for full release gates.

- Android playback now uses native mpv (`PlaybackBackend.androidMpv`) as the primary path, with Media3/ExoPlayer as the automatic fallback and m3u-editor server transcode as the final fallback when direct playback fails.
- Native mpv playback has only been confirmed via limited manual testing on physical Android TV hardware; subtitle rendering, HDR, and broader device/codec QA remain open.
- Emulator logs are supplemental only. Release sign-off requires physical Android phone/tablet QA and physical Android TV hardware QA on the target API level.

## Toolchain versions

| Tool | Version |
|---|---|
| Flutter SDK | 3.50.4 (pinned in `.github/workflows`) |
| flutter-tvos | 1.13.2 (Flutter 3.50.2, the newest port so far) |
| Dart | `^3.12.0` |
