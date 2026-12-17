# Research: sauna and cold plunge

Collected 2026-12-16. Goal: log sessions, show progress in each, and measure how they affect sleep and the overall health score.

## Sauna

**Laukkanen et al. 2015, JAMA Internal Medicine (2,315 Finnish men, 20 years)** — vs once a week, 2–3 sessions/week: 24 % lower all-cause mortality; 4–7/week: 40 % lower; sudden cardiac death HR 0.37 at 4–7/week. Sessions over 19 min linked to less sudden cardiac death. Observational, men only, almost everyone used a sauna.
https://pubmed.ncbi.nlm.nih.gov/25705824/

**Acute HRV response** — HRV drops in the sauna, rises above baseline while cooling down, back near baseline after ~30 min.
https://jyx.jyu.fi/jyx/Record/jyx_123456789_65064

**Regular sauna after exercise, RCT, Physiological Reports 2025** — no extra HRV benefit over exercise alone.

**Sleep** — no good trial shows evening sauna improves sleep (a Krakow/Bergen trial, NCT06125639, is running). The mechanism is plausible: warm bath/shower **1–2 h before bed** shortens time to fall asleep by ~10 min (Haghayegh 2019 meta-analysis, 13 studies), because heat pushes blood to hands and feet and core temperature then drops. Oura and Ultrahuman member data disagree (more deep sleep vs less), so it likely depends on the person and timing.
https://clinicaltrials.gov/study/NCT06125639
https://pubmed.ncbi.nlm.nih.gov/31102877/

## Cold plunge / cold showers

**Cain et al. 2025, PLOS ONE meta-analysis (11 RCTs, 3,177 people)** — stress lower 12 h after cold immersion; better sleep quality and quality of life (sleep data from men only); inflammation briefly up right after; no effect on mood or immune measures.
https://pubmed.ncbi.nlm.nih.gov/39879231/

**Buijze et al. 2016, PLOS ONE RCT (3,018 people)** — 30, 60 or 90 s cold at the end of a daily shower: 29 % fewer sick days off work, but **not fewer days ill**. Length of cold made no difference.
https://pmc.ncbi.nlm.nih.gov/articles/PMC5025014

**Habituation (how you "improve")** — the cold shock response (gasping, fast breathing) shrinks after a few immersions and stays reduced for 7–14 months; the heart-rate spike adapts less consistently.
https://pubmed.ncbi.nlm.nih.gov/11072768/
https://pmc.ncbi.nlm.nih.gov/articles/PMC4580772

**Cold right after strength training blunts muscle growth** — meta-analyses (Piñero et al. 2024 on hypertrophy; 2023 on strength, mostly when the trained limbs are cooled). Relevant for Frivik Lift users: leave a few hours between lifting and a plunge, or plunge on rest days.
https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11235606/
https://pubmed.ncbi.nlm.nih.gov/35068365/

**Søberg et al. 2021, Cell Reports Medicine** — 8 winter swimmers who alternate cold and sauna had altered brown-fat thermoregulation and more heat production in cold. Tiny, observational.
https://pubmed.ncbi.nlm.nih.gov/34755128/

## Logging: manual entry in our app

HealthKit has no sauna or cold plunge type, so sessions are entered by hand in our app and stored in our own database (no Watch workout needed).

**Sauna event**
- date and start time
- temperature (°C)
- rounds: length of each (minutes)
- optional: sauna type (Finnish / infrared / steam), cool-down between rounds, how it felt

**Cold plunge event**
- date and start time
- water temperature (°C)
- rounds: length of each (minutes and seconds)
- optional: type (plunge / shower / open water), how it felt

A sauna and a cold plunge on the same day can be entered as one contrast session (sauna round, plunge, sauna round…).

The Watch stays off during sessions: Apple says no sauna for non-Ultra models, Ultra only up to 55 °C (a Finnish sauna is 70–100 °C), and no steam rooms (https://support.apple.com/109522). The app also needs the session times so it can ignore missing or odd Watch data in that window (no wrist = no heart rate; a hot wrist after the sauna).

## Tracking progress

| | Sauna | Cold plunge |
|---|---|---|
| Per session | total minutes, rounds, temperature | total time, rounds, water temperature |
| Weekly | sessions and minutes vs Laukkanen bands (2–3, 4–7/week) | sessions and minutes per week |
| Progress | longer or hotter rounds over time | longer time at the same temperature, or the same time in colder water (e.g. personal best per temperature band) |
| Streaks | weeks in a row hitting your target | same |

## Long-term view (months to years)

### Sauna tolerance
- Chart per temperature band (e.g. 70–79, 80–89, 90+ °C): longest round and total minutes per session over time, with a trend line.
- Milestones: first 15-min round at 80 °C, first 20-min session above 19 min total (the Laukkanen threshold), personal best per band.
- Weekly heat dose: sauna minutes per week, with the 2–3 and 4–7 sessions/week bands shaded.
- Heat acclimation is fast: most adaptation happens in the first ~3 weeks / 9–12 sessions (Kirby 2021: in sauna-trained runners heart rate in heat dropped 11 bpm more than controls at 3 weeks; 7 weeks added little). Expect quick gains, then a plateau; a long break loses some of it.
  https://pmc.ncbi.nlm.nih.gov/articles/PMC7862510/
  https://pubmed.ncbi.nlm.nih.gov/25432420/

### Health parameters next to sauna dose
Monthly view: sauna minutes per week (bars) against each metric (line). All metrics come from HealthKit.

| Metric (HealthKit) | What research suggests | Evidence |
|---|---|---|
| Resting heart rate | may fall slightly with heat acclimation | weak |
| HRV | no lasting change beyond exercise alone (2025 RCT) | moderate (null) |
| VO2max (Watch cardio fitness) | rises with post-exercise sauna in runners; 32 % longer time to exhaustion (Scoon 2007, n=6) | small trials |
| Blood pressure (if user logs a cuff) | ~−2.5 mmHg systolic, not significant overall; clearer in people with heart risk and with exercise + sauna (2022 RCT) | mixed |
| Sleep (duration, efficiency, deep) | see below | untested |
| Wrist temperature, illness warnings | — | exclude sauna nights from baseline |
| Long-term risk (not measurable in the app) | lower dementia (HR 0.34 at 4–7/week), lower CRP, lower hypertension risk, lower mortality | observational, Finnish men |

https://pubmed.ncbi.nlm.nih.gov/35785965/
https://pubmed.ncbi.nlm.nih.gov/16877041/
https://pubmed.ncbi.nlm.nih.gov/27932366/
https://pubmed.ncbi.nlm.nih.gov/29897261/

### How to show it honestly
- Before/after: compare a metric's average in the 4 weeks before starting (or before a big increase) with the 4 weeks after the first 3 weeks of acclimation.
- Rolling correlation: 4-week sauna minutes vs 4-week metric average, only after ~3 months of data, with an uncertainty range.
- Show likely confounders on the same chart: training volume (workouts in HealthKit, including Frivik Lift if it writes there), season, illness periods, alcohol tags. Say "these moved together", never "sauna caused this".

## Effect on my sleep (personal experiment)

- Tag each night with: sauna/cold yes or no, and **hours before bed**.
- Compare tagged vs untagged nights for sleep duration, efficiency, time awake, deep sleep, lowest HR, HRV, temperature. Use the person's own nights only and show the difference with an uncertainty range; say "not enough data yet" until there are ~10 nights in each group.
- Also look by timing (e.g. sauna <1 h vs 1–3 h before bed), since the warm-bath research points to 1–2 h.
- A late sauna can raise night HR and wrist temperature: the illness warning must know about these tags so it doesn't fire for them.

## In the overall health score

- Sauna frequency can add a small, research-based bonus (2–3/week good, 4–7/week better). Keep it small: the evidence is observational.
- Cold exposure: mention stress and sleep findings, no score bonus beyond consistency; the evidence is thin.
- Safety notes in the app: no alcohol before sauna, care with heart conditions, low blood pressure or pregnancy; never plunge alone in open water.
