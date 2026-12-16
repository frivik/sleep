# Research: predicting colds and other illness from overnight vitals

Collected 2026-12-16. The common idea in every study: compare tonight with **your own baseline**; infection raises resting heart rate, skin temperature and respiratory rate, lowers HRV, and changes sleep and steps, often 1–3 days before you feel sick.

## Colds and flu specifically

**Grzesiak et al. 2021, JAMA Network Open (Duke)** — the only study where people were deliberately infected: 31 with H1N1 flu, 18 with rhinovirus (the common cold). Wrist sensor (heart rate, skin temperature, movement). Before any symptoms, models told infected from not infected with **90 % accuracy for flu and 89 % for the cold**, and partly predicted how bad it would get. Small, controlled, lab-grade wristband.
https://jamanetwork.com/journals/jamanetworkopen/fullarticle/2784555

**JMIR 2024, flu in everyday life (Fitbit)** — wearable + symptoms AUC 0.75 vs 0.74 for symptoms alone. Top features: cough, **resting heart rate during sleep**, fever. Detecting flu in the real world is much harder than in the lab.
https://jmir.org/2024/1/e47879

**Fitbit influenza-like illness study** — during illness: fewer steps, lower sleep efficiency, longer sleep, higher resting heart rate.
https://pmc.ncbi.nlm.nih.gov/articles/PMC10131710

**Fever from Oura data, Sensors 2024** — skin temperature, heart rate and sleep around a reported fever day trained a fever classifier.
https://pmc.ncbi.nlm.nih.gov/articles/PMC10975930

## COVID studies (most of the evidence, same signals)

**TemPredict / Oura, Mason et al. 2022, Scientific Reports (63,000+ people)** — heart rate, HRV, respiratory rate, temperature and activity together flagged COVID about **2.75 days before a test**. Oura's Symptom Radar (launched Dec 2024) is built on this plus member-tagged illness; it runs on the phone and says which metric moved. No independent validation of Symptom Radar itself.
https://pubmed.ncbi.nlm.nih.gov/35236896/
https://ouraring.com/blog/inside-the-ring-symptom-radar/

**Mishra et al. 2020, Nature Biomedical Engineering (Stanford)** — 81 % of COVID cases showed changes in heart rate, steps or sleep; **63 % detectable before symptoms** from rises in resting heart rate (retrospective).
https://www.nature.com/articles/s41551-020-00640-6

**Alavi et al. 2022, Nature Medicine (Stanford, prospective, real time; ~1,000 Apple Watches among 2,155 smartwatches)** — alerts from **overnight resting heart rate vs personal baseline** caught ~80 % of infections before or at symptom onset. The "NightSignal" method was most sensitive (78 %); false alarms came from other stresses (alcohol, travel, hard exercise), which the authors count as useful "stress events".
https://pmc.ncbi.nlm.nih.gov/articles/PMC8799466/

**Hirten et al. 2021, JMIR (Mount Sinai "Warrior Watch", Apple Watch)** — Apple Watch HRV (SDNN) daily rhythm changed up to 7 days before a positive test. Directly relevant: it used the same sparse Apple HRV we can read.
https://www.jmir.org/2021/2/e26107

**Quer et al. 2021, Nature Medicine (DETECT, 30,000 people)** — wearable data + symptoms AUC 0.80 vs 0.71 for symptoms alone.
https://pmc.ncbi.nlm.nih.gov/articles/PMC8655005

## What this means for the app

- **Feasible with Apple Watch:** overnight resting heart rate (strongest single signal, validated on Apple Watch), wrist temperature (Series 8+), respiratory rate, HRV trend, sleep duration/efficiency, steps.
- **Method:** per-person baseline (e.g. last 28–60 healthy nights), score each night by how many signals are out of range and by how much (z-scores), require 2+ signals or 2 nights in a row, like Apple Vitals and NightSignal. Ask "how do you feel?" when it fires; adding symptoms improves accuracy.
- **Honest expectations:** expect roughly 60–80 % of infections caught, often 1–3 days early, with false alarms after alcohol, late meals, hard training, travel/jet lag, altitude, and the menstrual cycle (temperature). Let the user tag those so they're excluded from the baseline and explain alerts.
- **Learn from the user:** let people tag "got sick" days, then tune their personal thresholds over time (Oura does this with member tags).
- Never present it as a diagnosis.
