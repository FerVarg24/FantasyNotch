# FantasyNotch

Your **Sleeper** (Fantasy Football) matchup score, live in your MacBook's notch. No browser, no phone app.

- **Compact:** your avatar on the left of the notch and `my points – opponent's points` on the right, with one decimal.
- **Expanded** (hover or click): both teams with avatar, name and total, and every starter with their points and whether they are yet to play, playing or done.
- **Scoring alerts:** when a player in your matchup gains or loses points, the notch shows it for a few seconds (see [Scoring alerts](#scoring-alerts)).
- **Menu bar:** refresh now, switch league, turn scoring alerts on or off, pick their style, open at login and quit. If your main display has no notch, the score shows in the menu bar title instead.

![Compact notch view: the generic team avatar on the left and the score 116.6 – 95.3 in green on the right, meaning you are winning](docs/images/notch.png)

*Compact notch view: team avatar on the left (here the generic one shown when there is no photo) and `my points – opponent's points` on the right, in green when you are winning.*

![Expanded view: two columns, "Your Team" with 116.6 points in green and "Equipo 4" with 95.3, each with its ten starters, their points and a status mark; at the bottom, "Actualizado hace 18 s" (the screenshot was taken in Spanish)](docs/images/notch-expanded.png)

*Expanded view: both teams with their total and every starter with their points and status (✓ done, ○ yet to play, ● playing, – no game data). At the bottom, how long ago it was updated. Both screenshots are real, from a test league.*

## Scoring alerts

When a player in your matchup changes points, the notch shows a 3-second card with the team that scored and the change, for example `+6.4 Hurts` or `−2.0 Hurts`: green if it helps you, red if it helps your opponent. If several arrive at once they play one after another and the rest are summed up as "+N more". Without a notch, the same text shows in the menu bar title, also 3 s per card.

- **They arrive with the score's delay**, about 60–120 s after the real play: the app alerts when the total changes, not when the play happens.
- **They don't say what the play was**, only how many points the player changed and for whom.
- **No alert is shown at launch, after switching league, or after a gap of more than 10 minutes** (for example, after the Mac sleeps that long): the app takes that score as its starting point and alerts on the changes that follow.
- **If you open the expanded view**, pending alerts are dropped and no new ones show while it is open.
- **No sound or vibration**, and they are not system notifications: they live inside the notch.
- **How to turn them off or change them**, from the menu bar: *Scoring alerts* turns them on or off (on by default), *Include opponent* decides whether your opponent's changes also trigger alerts, and *Alert style* chooses between **Zones** (the text shows in the two areas beside the notch, which grow sideways; the default) and **Pill** (a pill drops down from the notch). The change applies from the next card, no restart needed.

Both styles animate with a gentle spring and, with "Reduce motion" on, they change without sliding. A card never takes focus away from what you are typing or blocks clicks to other apps: this was checked by hand with the real app on a MacBook Air M5 13" (see [`docs/manual-checks-notch.md`](docs/manual-checks-notch.md)).

## Requirements

- macOS 14 or later, on an Apple Silicon Mac (the release is `arm64` only).
- A Sleeper account with at least one NFL league in the current season. You only need your username; there are no passwords or sign-in.

## Installation (unsigned build)

Releases are published on [GitHub Releases](../../releases) as a `.zip` that is **not signed or notarized by Apple** (see [ADR 0004](docs/adr/0004-unsigned-sandboxed-distribution.md)). The first time you open it, macOS blocks it with *"Apple could not verify 'FantasyNotch' is free of malware…"*. That is expected for an unsigned app: you only need to allow it once.

1. In the latest release, under **Assets**, download **`FantasyNotch-<version>.zip`**. **Not** "Source code": that is the project's code, not the app.
2. Double-click the zip. `FantasyNotch.app` appears right next to it. Drag it to **Applications**.
3. Double-click the app. When macOS shows the warning, click **Done** (not "Move to Trash").
4. Open **System Settings → Privacy & Security** and scroll down to **Security**. You'll see *"'FantasyNotch' was blocked to protect your Mac"*. Click **Open Anyway**, confirm with your password or Touch ID, then click **Open Anyway** once more.
5. The **Connect your league** window opens: type your Sleeper username and pick your league.

After that the app lives in the **notch** and in the menu bar (🏈 icon). It has no Dock icon and no main window.

**Didn't see "Open Anyway"?** Try opening the app again, click **Done**, and go back to Privacy & Security: the button only shows for a while after a blocked attempt. Or run this in Terminal, which removes the "downloaded from the internet" flag and opens the app:

```bash
xattr -dr com.apple.quarantine /Applications/FantasyNotch.app && open /Applications/FantasyNotch.app
```

On macOS 14 you can also **right-click the app → Open**; since macOS 15 that shortcut no longer works.

## Building from source

You need Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (`brew install xcodegen`).

```bash
bash scripts/verify.sh          # swift test + xcodegen + xcodebuild
open FantasyNotch.xcodeproj     # after verify.sh (or `xcodegen generate`)
```

The Xcode project is generated from `project.yml` and is not checked in. To package a local `.zip` without publishing anything: `bash scripts/package-release.sh --dry-run`.

## How it's built

- `App/`: the SwiftUI app (notch, menu bar, onboarding, settings, integration).
- `Packages/SleeperKit/`: the Sleeper client, cache, polling and presentation logic. Tested with `swift test`, without the app.
- Design decisions in [`docs/adr/`](docs/adr/) and the specification in [`docs/specs/001-mvp/`](docs/specs/001-mvp/) (project docs are in Spanish).

## Privacy

- **No backend, no accounts, no telemetry.** The app talks to Sleeper directly from your Mac.
- The only things of yours it stores, locally in the app's preferences, are your Sleeper username (which is public), your user ID and your league ID.
- It also keeps a minimal on-disk copy of Sleeper's player catalog (ID, name, position and team) so it downloads it at most once a day.
- It runs with **App Sandbox** and only outgoing network access.
- It only connects to three Sleeper hosts: `api.sleeper.app` (the public, documented API), `api.sleeper.com` (game status; an **undocumented** Sleeper endpoint that may change without notice) and `sleepercdn.com` (the public CDN avatars are loaded from).

## Known limitations

- A game's "live" status depends on that undocumented endpoint, which may change without notice. The `in_game` value was observed with real games (2026-11-29); the game clock and down & distance are neither used nor verified. The live cases in the unit tests are still synthetic.
- The score arrives at most about 64 s after Sleeper publishes the change (measured on 2026-11-29 with real games; see "Frescura medida" in the [runbook](docs/runbook.md)). The delay between the play and Sleeper's data has not been measured, so the "up to 2 minutes in the worst case" is still theoretical for that part.
- The pill's height under the notch has not been measured yet.
- The interface is in English and Spanish and follows your macOS language.

## License

[MIT](LICENSE) © 2026 FerVarg24.
