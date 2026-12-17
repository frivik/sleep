import Foundation

/// The studies behind each score. Shown in the app so every number can be traced back.
enum Study: String, CaseIterable, Identifiable {
    case watson2015, yin2017, ohayon2017, windred2024, ohayon2004, altini2021, appleStages
    case benDov2007, kinnunen2020, pietila2018, krauchi, tempredict, mishra2020, alavi2022
    case hirten2021, grzesiak2021, quer2021, laukkanen2015, haghayegh2019, cain2025, buijze2016
    case pinero2024, kirby2021, sauna2022, laukkanenDementia, munoz2015

    var id: String { rawValue }

    var title: String {
        switch self {
        case .watson2015: "Adults need 7+ hours (AASM/SRS consensus, 2015)"
        case .yin2017: "Sleep duration and mortality (meta-analysis, 2017)"
        case .ohayon2017: "What is good sleep quality? (National Sleep Foundation, 2017)"
        case .windred2024: "Sleep regularity and mortality (UK Biobank, 2024)"
        case .ohayon2004: "Sleep stages across the lifespan (meta-analysis, 2004)"
        case .altini2021: "Sleep staging from a wearable (Oura, 2021)"
        case .appleStages: "Apple Watch sleep stages vs sleep lab (2024)"
        case .benDov2007: "Night heart-rate dip and mortality (2007)"
        case .kinnunen2020: "Wearable HRV vs ECG during sleep (2020)"
        case .pietila2018: "Alcohol and night-time recovery (4,098 people, 2018)"
        case .krauchi: "Warm hands and feet help you fall asleep (Kräuchi; Raymann 2005)"
        case .tempredict: "Wearables flag infection days early (TemPredict, 2022)"
        case .mishra2020: "Pre-symptomatic detection from smartwatches (Stanford, 2020)"
        case .alavi2022: "Real-time illness alerts from night heart rate (Stanford, 2022)"
        case .hirten2021: "Apple Watch HRV before infection (Mount Sinai, 2021)"
        case .grzesiak2021: "Detecting flu and the common cold before symptoms (Duke, 2021)"
        case .quer2021: "Wearables + symptoms beat symptoms alone (DETECT, 2021)"
        case .laukkanen2015: "Sauna frequency and mortality (Finland, 2015)"
        case .haghayegh2019: "Warm bath 1–2 h before bed (meta-analysis, 2019)"
        case .cain2025: "Cold-water immersion and wellbeing (meta-analysis, 2025)"
        case .buijze2016: "Cold showers and sick days (RCT, 3,018 people, 2016)"
        case .pinero2024: "Cold after lifting reduces muscle growth (meta-analysis, 2024)"
        case .kirby2021: "Sauna after training: fast heat acclimation (2021)"
        case .sauna2022: "Exercise + sauna: fitness and blood pressure (RCT, 2022)"
        case .laukkanenDementia: "Sauna frequency and dementia (Finland, 2017)"
        case .munoz2015: "HRV from 1-minute readings (3,387 adults, 2015)"
        }
    }

    var finding: String {
        switch self {
        case .watson2015: "Regularly sleeping under 7 hours is linked to weight gain, diabetes, high blood pressure, heart disease, depression and higher mortality."
        case .yin2017: "U-shaped risk curve with the lowest risk at about 7 hours; risk rises 6 % per hour less and 13 % per hour more."
        case .ohayon2017: "Good sleep: falling asleep within 30 min, sleep efficiency ≥ 85 %, few awakenings over 5 min, little time awake. No consensus on stage percentages."
        case .windred2024: "The most regular sleepers had 20–48 % lower mortality than the least regular. Regularity predicted mortality better than duration."
        case .ohayon2004: "Deep sleep falls with age; REM falls slightly; light sleep and time to fall asleep rise."
        case .altini2021: "Sleep vs wake about 96 % accurate, four stages 79 %. Two human experts agree only 82–83 %."
        case .appleStages: "Apple Watch Series 8 detected sleep ≥ 95 % of the time compared with a sleep lab. Stages count little in the score."
        case .benDov2007: "People whose heart rate barely dropped at night had 2.7× higher mortality. It is a recovery signal, not a sleep-quality one."
        case .kinnunen2020: "Night heart rate and RMSSD from a ring matched ECG well. HRV differs a lot between people, so only your own baseline counts."
        case .pietila2018: "Alcohol cut HRV-based night recovery by 9, 24 and 39 points for low, moderate and high intake."
        case .krauchi: "Heat loss through hands and feet is the best predictor of falling asleep fast; warming the skin 0.8 °C shortened sleep onset by 26 %."
        case .tempredict: "Heart rate, HRV, breathing rate and temperature together flagged COVID about 2.75 days before a test (63,000+ people)."
        case .mishra2020: "81 % of infections changed heart rate, steps or sleep; 63 % were detectable before symptoms from resting heart rate."
        case .alavi2022: "Alerts from overnight resting heart rate vs personal baseline caught about 80 % of infections before or at symptom onset. Alcohol, travel and hard training caused false alarms."
        case .hirten2021: "Apple Watch HRV (SDNN) rhythm changed up to 7 days before a positive test."
        case .grzesiak2021: "In people deliberately infected, wrist sensors spotted flu (90 %) and the common cold (89 %) before symptoms."
        case .quer2021: "Wearable data plus symptoms: AUC 0.80 vs 0.71 for symptoms alone (30,000 people)."
        case .laukkanen2015: "Compared with once a week, 2–3 sessions: 24 % lower mortality; 4–7 sessions: 40 % lower. Sessions over 19 min linked to fewer sudden cardiac deaths. Observational, men only."
        case .haghayegh2019: "Warm baths or showers 1–2 hours before bed shortened time to fall asleep by about 10 minutes."
        case .cain2025: "Lower stress 12 hours after cold immersion, better sleep quality (men only) and quality of life; brief rise in inflammation right after."
        case .buijze2016: "30–90 s cold at the end of a daily shower: 29 % fewer sick days off work, but not fewer days ill."
        case .pinero2024: "Cold immersion right after strength training reduces muscle growth. Plunge on rest days or hours after lifting."
        case .kirby2021: "Most heat adaptation happens in the first 3 weeks (9–12 sessions); 7 weeks added little."
        case .sauna2022: "Sauna after exercise improved fitness, systolic blood pressure and cholesterol more than exercise alone over 8 weeks."
        case .munoz2015: "RMSSD from readings as short as 10–60 seconds closely matched the standard 5-minute recording. Frivik Sleep computes RMSSD from the Watch's 1-minute beat-to-beat readings."
        case .laukkanenDementia: "4–7 sessions a week linked to a 66 % lower dementia risk vs once a week. Observational, men only."
        }
    }

    var url: URL {
        let s: String
        switch self {
        case .watson2015: s = "https://pmc.ncbi.nlm.nih.gov/articles/PMC4434546/"
        case .yin2017: s = "https://pubmed.ncbi.nlm.nih.gov/28889101/"
        case .ohayon2017: s = "https://pubmed.ncbi.nlm.nih.gov/28346153/"
        case .windred2024: s = "https://pubmed.ncbi.nlm.nih.gov/37995126/"
        case .ohayon2004: s = "https://pubmed.ncbi.nlm.nih.gov/15586779/"
        case .altini2021: s = "https://pubmed.ncbi.nlm.nih.gov/34201861/"
        case .appleStages: s = "https://pubmed.ncbi.nlm.nih.gov/39460013/"
        case .benDov2007: s = "https://pubmed.ncbi.nlm.nih.gov/17954807/"
        case .kinnunen2020: s = "https://pmc.ncbi.nlm.nih.gov/articles/PMC8763843/"
        case .pietila2018: s = "https://mental.jmir.org/2018/1/e23"
        case .krauchi: s = "https://pubmed.ncbi.nlm.nih.gov/15677527/"
        case .tempredict: s = "https://pubmed.ncbi.nlm.nih.gov/35236896/"
        case .mishra2020: s = "https://www.nature.com/articles/s41551-020-00640-6"
        case .alavi2022: s = "https://pmc.ncbi.nlm.nih.gov/articles/PMC8799466/"
        case .hirten2021: s = "https://www.jmir.org/2021/2/e26107"
        case .grzesiak2021: s = "https://jamanetwork.com/journals/jamanetworkopen/fullarticle/2784555"
        case .quer2021: s = "https://pmc.ncbi.nlm.nih.gov/articles/PMC8655005"
        case .laukkanen2015: s = "https://pubmed.ncbi.nlm.nih.gov/25705824/"
        case .haghayegh2019: s = "https://pubmed.ncbi.nlm.nih.gov/31102877/"
        case .cain2025: s = "https://pubmed.ncbi.nlm.nih.gov/39879231/"
        case .buijze2016: s = "https://pmc.ncbi.nlm.nih.gov/articles/PMC5025014"
        case .pinero2024: s = "https://www.ncbi.nlm.nih.gov/pmc/articles/PMC11235606/"
        case .kirby2021: s = "https://pmc.ncbi.nlm.nih.gov/articles/PMC7862510/"
        case .sauna2022: s = "https://pubmed.ncbi.nlm.nih.gov/35785965/"
        case .laukkanenDementia: s = "https://pubmed.ncbi.nlm.nih.gov/27932366/"
        case .munoz2015: s = "https://doi.org/10.1371/journal.pone.0138921"
        }
        return URL(string: s)!
    }

    enum Topic: String, CaseIterable {
        case sleep = "Sleep score"
        case vitals = "Heart, HRV and temperature"
        case illness = "Illness warning"
        case heatCold = "Sauna and cold plunge"
    }

    var topic: Topic {
        switch self {
        case .watson2015, .yin2017, .ohayon2017, .windred2024, .ohayon2004, .altini2021, .appleStages: .sleep
        case .benDov2007, .kinnunen2020, .munoz2015, .pietila2018, .krauchi: .vitals
        case .tempredict, .mishra2020, .alavi2022, .hirten2021, .grzesiak2021, .quer2021: .illness
        case .laukkanen2015, .haghayegh2019, .cain2025, .buijze2016, .pinero2024, .kirby2021, .sauna2022, .laukkanenDementia: .heatCold
        }
    }
}
