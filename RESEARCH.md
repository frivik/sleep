# Research: vitals and sleep quality

Collected 2026-12-16. Each entry: what was found, how strong it is, and what it means for the app.

## 1. Sleep duration, efficiency and continuity (the backbone)

**Watson et al. 2015, AASM/SRS consensus** — adults should sleep 7 h or more regularly; under 7 h is linked to weight gain, diabetes, hypertension, heart disease, depression and higher mortality. No upper limit set.
https://pmc.ncbi.nlm.nih.gov/articles/PMC4434546/

**Yin et al. 2017, JAHA dose-response meta-analysis** — U-shaped curve, lowest risk at about 7 h. All-cause mortality RR 1.06 per hour below 7 h, 1.13 per hour above.
https://pubmed.ncbi.nlm.nih.gov/28889101/

**Ohayon et al. 2017, National Sleep Foundation sleep quality recommendations** — Delphi panel over 277 studies. Agreed markers of good sleep: sleep latency ≤30 min, sleep efficiency ≥85 %, few awakenings >5 min, low wake after sleep onset (WASO). Little or no consensus on sleep stage percentages or naps.
https://pubmed.ncbi.nlm.nih.gov/28346153/

→ App: duration, efficiency, latency and WASO are the best-supported parts of a sleep score. Stage percentages should weigh less.

## 2. Sleep regularity

**Windred et al. 2024, Sleep (UK Biobank, ~61,000 people with accelerometers)** — the most regular sleepers had 20–48 % lower all-cause mortality than the least regular. Regularity (Sleep Regularity Index, SRI) predicted mortality better than duration.
https://pubmed.ncbi.nlm.nih.gov/37995126/

**Cribb et al. 2023, eLife (UK Biobank)** — independent analysis, non-linear SRI–mortality relationship.
https://elifesciences.org/articles/88359

→ App: a regularity score (SRI over the last 7–14 nights, or bedtime/wake-time variability) is well justified and something Oura only partly shows.

## 3. Sleep stages (deep / REM)

**Ohayon et al. 2004, Sleep meta-analysis (65 studies, 3,577 people aged 5–102)** — deep sleep (slow-wave) % falls with age; REM % falls slightly; efficiency and total sleep fall; latency and light sleep rise.
https://pubmed.ncbi.nlm.nih.gov/15586779/

**Altini & Kinnunen 2021, Sensors (Oura authors, 440 nights, 106 people vs PSG)** — sleep/wake 96 % accurate; 4-stage 79 %. Movement alone gave only 57 % for 4 stages; adding heart rate/HRV and circadian features made the difference. Human scorers agree with each other only 82–83 %.
https://pubmed.ncbi.nlm.nih.gov/34201861/

**Independent 2024 Sensors comparison (Oura Gen3 vs PSG, 35 adults)** — stage sensitivity ~76–80 %, no significant difference from PSG for wake/light/deep/REM totals.
https://pubmed.ncbi.nlm.nih.gov/39460013/

→ App: compare stage amounts to age norms, not to one fixed target. Show stages as estimates and weight them lightly.

## 4. Resting heart rate and nocturnal dipping

**Ben-Dov et al. 2007, Hypertension** — a blunted drop of heart rate during sleep was independently linked to all-cause mortality (lowest-dipping decile HR 2.67 vs highest).
https://pubmed.ncbi.nlm.nih.gov/17954807/

**2025 cross-sectional study** — blunted HR dip marks higher cardiovascular risk but was not linked to bad subjective sleep that night.
https://pubmed.ncbi.nlm.nih.gov/39937094/

→ App: track lowest night HR and the time it is reached (an early low = recovered; a low near morning or a raised night HR = stress, late meal, alcohol, illness). Treat dipping as a health/recovery signal, not a sleep-quality signal.

## 5. Heart rate variability (HRV, RMSSD)

**Kinnunen et al. 2020 (Oura vs ECG, 35 adults)** — Oura measures nocturnal HR and RMSSD accurately; other HRV measures less so.
https://pmc.ncbi.nlm.nih.gov/articles/PMC8763843/

**Pietilä et al. 2018, JMIR Mental Health (4,098 people, real life)** — alcohol cut HRV-based night recovery in a dose-dependent way: −9, −24, −39 percentage points for low, moderate, high intake. Fitness and sex didn't protect; effects were stronger in younger people.
https://mental.jmir.org/2018/1/e23

**Lee et al. 2025, Frontiers in Psychiatry (82 people, Galaxy Watch)** — HRV features (LF/HF) helped predict wake after sleep onset.
https://www.frontiersin.org/articles/10.3389/fpsyt.2025.1591448/full

**Mixed evidence**: a PSQI study found no RMSSD difference between good and poor sleepers.
https://pmc.ncbi.nlm.nih.gov/articles/PMC8763843/table/T3

→ App: HRV is very individual. Compare each night with the person's own baseline (e.g. ln RMSSD vs a 7-day and 30–60-day rolling mean with a normal band), never with population numbers. This baseline method comes from sports-science HRV work (Plews, Buchheit and others); not re-verified in this search.

## 6. Skin temperature

**Distal–proximal skin temperature gradient (Kräuchi and others)** — heat loss through hands and feet is the best predictor of how fast you fall asleep, better than core temperature or melatonin. Warming the skin by ~0.8 °C shortened sleep onset by ~26 % (Raymann et al. 2005).
https://pubmed.ncbi.nlm.nih.gov/15677527/
https://pubmed.ncbi.nlm.nih.gov/11682282/

**TemPredict (Oura, Scientific Reports 2020/2022)** — deviation of night skin temperature from the person's baseline tracked fever and COVID-19, sometimes before symptoms.
https://link.springer.com/10.1038/s41598-020-78355-6
https://pmc.ncbi.nlm.nih.gov/articles/PMC8891385

**Stanford biosensor study 2017** — raised HR and skin temperature vs personal baseline matched inflammation (CRP).
https://med.stanford.edu/news/all-news/2017/01/wearable-sensors-can-tell-when-you-are-getting-sick.html

→ App: show temperature as deviation from baseline (°C), flag sustained rises as possible illness. Also tracks the menstrual cycle (not researched here yet).

## 7. Respiratory rate

**COVID wearable studies (WHOOP and others)** — night respiratory rate rises with infection; rate during deep sleep is the most stable measure.
https://pmc.ncbi.nlm.nih.gov/articles/PMC7728254
https://pmc.ncbi.nlm.nih.gov/articles/PMC8443549

→ App: respiratory rate is very stable night to night, so a jump of ~1 breath/min above baseline is a meaningful flag (illness, alcohol, altitude). Evidence is mostly COVID-specific.

## 8. Blood oxygen (SpO2) and breathing disturbances

**Ring oximeter vs PSG, Frontiers in Sleep 2025 (90 studies)** — ring-derived oxygen desaturation index (ODI ≥4 %) tested for spotting moderate-to-severe sleep apnea.
https://www.frontiersin.org/articles/10.3389/frsle.2025.1549272/full

**Hypoxic burden from oximetry alone** — area under desaturation curves per hour; linked to adverse outcomes and computable from wearables.
https://pmc.ncbi.nlm.nih.gov/articles/PMC10632930

→ App: report ODI / “breathing disturbance” as a screening hint only, with a clear “see a doctor” message, never a diagnosis.

## Design principles that follow

1. Personal baselines beat population norms for HR, HRV, temperature and respiratory rate.
2. Duration, efficiency, latency, WASO and regularity have the strongest evidence for “sleep quality”; stages and HRV are supporting signals.
3. Every score should show which inputs moved it and cite the study behind it.
4. Health flags (temperature, respiratory rate, SpO2) are hints, not diagnoses.
