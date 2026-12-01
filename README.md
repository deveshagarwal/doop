<p align="center"><img src="docs/assets/icon.png" alt="DOOP" width="84"></p>

<h1 align="center">DOOP</h1>

<p align="center"><b>Recovery, strain, sleep and food, scored against you. On your phone, nowhere else.</b></p>

<p align="center">
  <img src="docs/assets/1-today.png" alt="Today" width="200">
  <img src="docs/assets/2-sleep.png" alt="Sleep" width="200">
  <img src="docs/assets/3-fuel.png" alt="Fuel" width="200">
  <img src="docs/assets/5-what-moves-you.png" alt="What moves you" width="200">
</p>

DOOP is a WHOOP-style iPhone app for any wearable that writes to Apple Health: Fitbit (through Google Health),
WHOOP, Oura, Apple Watch, Garmin, smart scales. It turns what your devices already record into recovery, strain and
sleep scores, learns which habits actually change your mornings, and tracks food and weight with a calorie target
that learns your real burn. No servers, no accounts, no cloud AI.

> **Unofficial parody. Not affiliated with WHOOP.** DOOP is an independent, non-commercial, open-source project. It is
> not affiliated with, endorsed by, sponsored by or connected to WHOOP, Inc., and shares no code, designs, data or
> assets with WHOOP. WHOOP is a trademark of WHOOP, Inc. Google, Fitbit and Google Health are trademarks of Google LLC,
> and Apple Health is a trademark of Apple Inc.; DOOP is not affiliated with or endorsed by any of them. Not a medical device.

## Install

| Way | How | Notes |
|---|---|---|
| **SideStore / AltStore** (easiest) | Add this source, then tap DOOP: `https://raw.githubusercontent.com/deveshagarwal/doop/main/altstore-source.json` | Signs with your own free Apple ID and re-signs every 7 days on its own. No Mac needed after setup. |
| **Direct download** | [`DOOP-vX.ipa`](https://github.com/deveshagarwal/doop/releases/latest) from Releases, opened in SideStore or AltStore | Same signing as above. |
| **Build it yourself** | Xcode 26+, see [SETUP.md](SETUP.md) | Free Apple ID works; installs last 7 days. |

Requires iOS 26. Typed food logging uses Apple Intelligence when it's on (iPhone 15 Pro or newer) and a simpler parser
when it isn't.

## What it does

- **Today:** recovery, strain and sleep in one glance, under a glass sphere that beats at your resting heart rate.
  Swipe the big number for resting HR, calories left or weight change.
- **Sleep:** Nightlines (30 nights as receding hills on a clock axis), consistency, tonight's need and bedtime,
  stages when your device shares them and an asleep/awake view when it doesn't.
- **Fuel:** type a meal in plain words ("2 eggs, toast and an oat latte") and get foods, portions and macros from the
  USDA database, all editable before it saves. A calorie target that learns your real burn from intake vs weight trend,
  meals on a timeline, and weight, energy, health monitor and healthspan pages.
- **Train:** training load (acute:chronic), fitness vs fatigue, weekly strain, what each workout costs your next morning.
- **Learn:** an automatic day log, "what moves you" (each habit's effect on tomorrow, with uncertainty), discoveries,
  an explorer for any metric against any other, a weekly report, and every other Apple Health type you have.
- **Watches over you:** an illness watch across overnight vitals, a gait-based injury watch from your iPhone's walking
  data, heart-rate alerts and other readings when a device records them.

## Your data

```
Wearable (Fitbit via Google Health, WHOOP, Oura, Watch…) → Apple Health → DOOP   sleep, heart rate, workouts, vitals
Smart scale (Omada, Withings…) → Apple Health → DOOP                            weight, body fat
Any food app → Apple Health → DOOP, or log in DOOP's Fuel tab                     meals and macros
Calendar (read-only) · weather (Open-Meteo, rounded location) · time zone          late meetings, hot nights, travel
Google Health API (optional, your own sign-in)                                     HRV, which Apple Health doesn't get from Fitbit
```

Everything is stored and computed on the phone. The only things that leave it: your location rounded to about 1 km for
the weather, and requests to Google if you connect it. Meals you log are saved to Apple Health so other apps can use
them. Full details in the [privacy policy](https://deveshagarwal.github.io/doop/privacy.html).

## Tested, not guessed

| Model | Method | Validation |
|---|---|---|
| Tomorrow forecast | Ridge regression on tonight's plan, today's strain/recovery and habits; walk-forward backtest | LifeSnaps (51 real Fitbit users): ±9.9 points on a 0 to 100 scale, better than carrying today forward for 42 of 51 |
| Typed food logging | On-device model splits the meal, picks the USDA match; rules read portions | NutriBench (200 meals): median miss 60 kcal, protein within ~4 g ([details](Validation/Food)) |
| Illness watch | Grouped multi-signal deviation, 2-night persistence | LifeSnaps: ~2.9 alert episodes per person-year |
| Calorie target | Mifflin-St Jeor plus measured activity, then energy balance from intake vs trend weight | Self-tests on simulated intake and weight |
| Habit effects | Ridge regression holding other habits, strain, bedtime and weekend steady; 95% intervals | Recovers planted effects in demo data |
| Training load | Banister fitness-fatigue, acute:chronic ratio, needs band-measured days | Demo |
| Gait watch | 3 days of walking asymmetry or double support above your 30-day normal | Self-tests |
| Healthspan | VO₂max fitness age, walking speed, resting HR, steps, sleep (capped, heuristic) | Not validated |

Methods and citations are in each engine's doc comments under `Core/Metrics/`. `cd SelfTest && swift run` runs 59 checks
on a Mac without Xcode.

## Layout

```
Core/        engines, also a Swift package for tests: Models, Metrics, Food, Google, Demo
App/         SwiftUI app: tabs, HealthKit/Calendar/Weather sources, food parser, notifications, Metal sphere
Widget/      WidgetKit extension · Shared/ snapshot shared via App Group
SelfTest/    engine checks on demo data
Validation/  real-data checks: LifeSnaps (recovery) and Food (NutriBench, Nutrition5k)
scripts/     release.sh builds the .ipa and publishes a release
docs/        website and privacy policy (GitHub Pages)
```

## License

[MIT](LICENSE). Portions of `Core/Google/` are adapted from [Pulse](https://github.com/Luraxx/pulse) and remain under
the Apache License 2.0 (see [NOTICE](NOTICE) and [LICENSE-PULSE](LICENSE-PULSE)). Food data is from USDA FNDDS (public
domain). The license covers the code only; it grants no rights to WHOOP's, Google's or Apple's trademarks.
