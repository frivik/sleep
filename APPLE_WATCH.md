# What Apple Watch records, and what we can do with it

Collected 2026-12-16. Pairs with RESEARCH.md.

## Data Apple Watch writes to Apple Health during sleep

| Data (HealthKit type) | Watches | Notes |
|---|---|---|
| Sleep stages (`sleepAnalysis`: inBed, awake, asleepCore, asleepDeep, asleepREM) | Series 4+ (stages since watchOS 9) | Core = AASM stage 1+2, Deep = stage 3. Awake samples appear only between two sleep samples. `inBed` is unreliable (missing on some iOS 18 setups). |
| Heart rate (`heartRate`) | all | Periodic samples through the night; also daily `restingHeartRate`. |
| HRV (`heartRateVariabilitySDNN`) | all | **SDNN, not RMSSD.** Only ~3–4 short readings a night, at irregular times. Each reading carries beat-to-beat data (`InstantaneousBeatsPerMinute` in the export), so RMSSD can be computed for those windows. Series 12 / Ultra 4 also show overnight HRV in the Vitals app. |
| Respiratory rate (`respiratoryRate`) | Series 3+ | Measured during sleep. |
| Wrist temperature (`appleSleepingWristTemperature`) | Series 8+, all Ultra | One nightly value; Apple shows it as deviation from baseline. |
| Blood oxygen (`oxygenSaturation`) | Series 6+ | US watches sold after Jan 2024 calculate it on the iPhone since Aug 2025. Background readings, sparse. |
| Breathing disturbances (`appleSleepingBreathingDisturbances`) | Series 9+, Ultra 2, SE 3 | Accelerometer-based, nightly value; Apple's sleep apnea notification uses 30 days of it. |

Apple's own **Sleep Score** (watchOS 26) is duration 50 pts + bedtime consistency 30 + interruptions 20; the exact formula isn't published. The **Vitals** app builds a 7-night baseline and alerts when 2+ overnight metrics leave the normal range.

## Accuracy (independent studies)

- Sleep vs wake: ≥95 % sensitivity (Apple Watch Series 8, Sensors 2024). https://pubmed.ncbi.nlm.nih.gov/39460013/
- Stages: underestimated deep sleep by ~43 min and overestimated light by ~45 min (same study). Six-device comparison: 53 % agreement on stages, kappa 0.20. https://www.ncbi.nlm.nih.gov/pmc/articles/PMC9412437/
- Apple white paper (Oct 2025, vendor): 97.9 % median sleep sensitivity. https://www.apple.com/kr/health/pdf/Estimating_Sleep_Stages_from_Apple_Watch_Oct_2025.pdf
- Sleep apnea notifications: Apple white paper, Sept 2024. https://apple.com/health/pdf/sleep-apnea/Sleep_Apnea_Notifications_on_Apple_Watch_September_2024.pdf

## Research metric → can we compute it from Apple Watch?

| Metric (RESEARCH.md) | Status | How |
|---|---|---|
| Total sleep time | ✅ good | Sum of core + deep + REM |
| Sleep regularity (SRI, bedtime variability) | ✅ good | From sleep start/end over 7–14 nights |
| Wake after sleep onset, awakenings | ✅ OK | Awake samples between sleep samples |
| Sleep efficiency | ⚠️ partial | Needs `inBed`, often missing; fall back to first-to-last sleep |
| Sleep latency | ⚠️ weak | Same `inBed` problem |
| Deep / REM vs age norms | ⚠️ low weight | Deep sleep is underestimated |
| Lowest night HR, HR dip | ✅ good | Night HR samples vs daytime HR |
| HRV vs personal baseline | ⚠️ limited | Few readings a night; compute RMSSD from beat-to-beat data, average per night |
| Temperature deviation | ✅ good (Series 8+) | Nightly value vs 30-day baseline |
| Respiratory rate deviation | ✅ good | Nightly value vs baseline |
| SpO2 / breathing disturbances | ⚠️ hint only | Sparse SpO2; use Apple's breathing disturbances value |

## Getting the data: iPhone app reading HealthKit

The app is an iPhone app that reads HealthKit directly (no Apple Watch app needed; the watch's built-in sleep tracking writes everything). This gives every type above, including `HKHeartbeatSeriesSample` (beat-to-beat data for RMSSD), with no export step. Use background delivery (`enableBackgroundDelivery`) so the morning report and illness check are ready when the user wakes. All data can stay on the device.
