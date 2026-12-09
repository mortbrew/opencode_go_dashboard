<p align="center">
  <img src="OpenCode%20Go/Assets.xcassets/AppIcon.appiconset/AppIcon.png" width="104" alt="OpenCode Go">
</p>

<h1 align="center">OpenCode Go</h1>

<p align="center">
  A live OpenCode Go subscription usage dashboard for iPhone and iPad —<br>
  a dark, monospace console for your rate limits.
</p>

## What it is

The app polls the OpenCode Go usage endpoint every 5, 10 or 30 seconds and turns the
JSON into something you can read at a glance: how much of each rate-limit window you
have used, when it resets, and how the usage has moved through the day, the week, the
month and the year. No browser, no refresh button.

## What it shows

- **Windows** — one ring per rate-limit window, green → amber → red at your own
  thresholds, with the reset countdown and the latest rate-limit hits.
- **History** — today, week, month, quarter and year, plus weekday, hour,
  weekday-by-hour and weekday-by-week breakdowns.
- **Heatmap** — a calendar of daily usage, one cell per day.
- **Streaks and peaks** — your longest clean runs and the busiest moments.
- **Compare** — any two windows side by side, and keys against each other.
- **Resets board** — everything that resets soon, in one list.
- **Settings** — refresh interval, amber and red thresholds, UTC or local time, log
  size and a compact layout.

## Privacy

Your key lives in the iOS Keychain and is sent only to `opencode.ai`. There is no
analytics, no account and no server of its own.

## Running it

Requires Xcode 26 and iOS 26. Open `OpenCode Go.xcodeproj`, run the **OpenCode Go**
scheme, and enter your key on the first screen (or add it to
`OpenCode Go/ENCRYPTED_KEYS.plist`, which is not committed).

<!-- Screenshots — drop the PNGs in docs/screenshots/ and uncomment this block.
<p align="center">
  <img src="docs/screenshots/today.png" width="30%" alt="Today">
  <img src="docs/screenshots/week.png" width="30%" alt="Week">
  <img src="docs/screenshots/heatmap.png" width="30%" alt="Heatmap">
</p>
-->
