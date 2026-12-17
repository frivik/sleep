# Frivik Sleep — App Store listing

Everything App Store Connect asks for, ready to paste. Character limits are Apple's.

## App information

| Field | Value |
|---|---|
| Name (30) | Frivik Sleep |
| Subtitle (30) | Sleep score, recovery & sauna |
| Bundle ID | app.frivik.sleep |
| SKU | frivik-sleep-ios-1 |
| Primary category | Health & Fitness |
| Secondary category | Lifestyle (optional) |
| Price | Free (no in-app purchases) |
| Version / build | 1.0 (1) — raise the build number for every upload |
| Copyright | 2026 *the seller name of your developer account* |
| Privacy policy URL | https://frivik.github.io/sleep/privacy.html |
| Support URL | https://frivik.github.io/sleep/ |

## Promotional text (170)

Free, no account, no ads. Turns what your Apple Watch records into a clear sleep score, spots when your body is under strain, and shows what sauna does to your sleep.

## Description (4000)

Frivik Sleep is a free sleep and recovery app. It reads what your Apple Watch already records in Apple Health and scores it against sleep research and your own normal. No watch app to install, no subscription.

SLEEP SCORE
• Duration, efficiency, staying asleep, regularity, deep and REM sleep, and night heart rate
• Deep and REM sleep compared with norms for your age
• Sleep Regularity Index: how alike your days and nights are
• Sleep stages night by night; tap a block to see its times
• Every part of the score links to the study behind it

HEALTH SCORE
• Sleeping heart rate, HRV, breathing rate, wrist temperature and blood oxygen against your usual range over the last 60 nights
• A warning when two or more vitals leave your normal range, a pattern that often shows up a day or two before a cold or flu
• Tag alcohol, late meals, hard training, travel or stress to explain a warning (a late sauna is picked up from your log), and see what each tag does to your sleep
• Not a medical device and not a diagnosis: a nudge to rest when your body seems to be fighting something

SAUNA & COLD PLUNGE
• Log sessions in seconds: temperature, rounds and how long each lasted
• Weekly minutes, streaks, personal bests and your longest round at each temperature
• The effect on your own sleep, with a range that shows how sure the estimate is
• Resting heart rate, HRV, VO₂max and blood pressure next to your sauna minutes, month by month

TRENDS
• Sleep score, total sleep, time awake, schedule and vitals over 2 weeks to a year
• Your normal range drawn in, so changes stand out

YOUR DATA STAYS WITH YOU
• No account, no ads, no tracking, no analytics
• Frivik Sleep has no networking code and never connects to the internet. Check it yourself in the App Privacy Report
• It only reads from Apple Health and never writes to it

Needs an Apple Watch that records sleep (watchOS 9 or later). Wrist temperature needs Series 8, Ultra or later. The sauna and cold plunge log works without a watch.

Free, forever. Part of Frivik: free, open-source apps without ads or accounts.

## Keywords (100, comma-separated, no spaces needed)

Words already in the name or subtitle (sleep, score, recovery, sauna) count anyway, so they're left out.

tracker,hrv,heart rate,rem,deep,cold plunge,illness,apple watch,health,rest,readiness,ice bath

## What's New (version 1.0)

First release.

## Screenshots

- iPhone (1206 × 2622, the size App Store Connect asks for): `Screenshots/iPhone-6.3/` — upload in file order.
  `Screenshots/iPhone-6.9/` has the full-size originals.
  1 sleep and health score, 2 sleep stages and vitals, 3 illness warning, 4 trends, 5 sauna log, 6 sauna's effect on sleep.
- No Apple Watch app, so no watch screenshots.

## App Privacy (the "nutrition label")

- **Do you or your third-party partners collect data from this app?** → **No, we do not collect data from this app.**
  Result on the App Store: *Data Not Collected*.
  (Health data that is read on the device and never leaves it isn't "collected" in Apple's sense.)

## Age rating

Answer **None / No** to every question (no violence, mature content, gambling,
user-generated content, web access or messaging), except **Health or wellness topics: Yes**
(sleep and recovery scores). Medical or treatment information: None — the app gives no
diagnosis or treatment, and says so next to every warning. Result: **9+**.

## Export compliance

Already answered in the build (`ITSAppUsesNonExemptEncryption = NO`); App Store Connect won't ask.

## Notes for App Review

Frivik Sleep works fully offline and needs no account or sign-in. It reads sleep and vitals
that an Apple Watch has written to Apple Health (read-only; it never writes to Health).

A review device without Apple Watch sleep data will show the welcome screen and then empty
"No nights yet" cards. To see the app with data, please watch the attached
screen recording, which uses made-up demo data from a development build.

What works without a watch: tap "Connect Apple Health", then open the Sauna & Cold tab and
tap "Log sauna" to add a session; the weekly goal, streak and charts update straight away.

> Before submitting: record the app with demo data (a Debug build launched with `-demoData`)
> and attach the video under App Review Information → Attachment.
