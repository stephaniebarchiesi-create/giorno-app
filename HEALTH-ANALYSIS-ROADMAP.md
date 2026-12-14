# Readiness and health analysis roadmap

## Required before releasing population comparisons

**Dual baselines.** For each eligible metric, offer two clearly separated comparisons. Personal improvement can coexist with a difference from a healthy reference population. Neither comparison may erase or override the other. This requirement covers Today, trends, readiness explanations and exported reports. It does not change the current prototype or its energy calculation.

| User-facing question | Evidence and display |
|---|---|
| How does this compare with my own history? | Show the individual’s previous observations, time window, number of valid days, statistic, units and direction of change. Exclude the current observation from its baseline. Explain missing days, uncertainty and changes in device or routine. If coverage is inadequate, show “Still learning your baseline.” |
| How does this compare with a healthy reference group? | Only show a percentile or distribution position when directly supported by a compatible published distribution. Identify who was studied, how health was defined, sample size, measurement method and relevant demographic group. Include source, year, limitations and uncertainty. If no appropriate comparison exists, say so and retain the personal view. |

**Interpretation.** Use distinct headings, labels and accessible descriptions. Never reduce both results to one traffic light or let a population difference cancel a personal improvement. Distinguish an increase or decrease from a beneficial change. Do not infer a diagnosis, prognosis, exercise clearance or safe activity level. Keep population position out of readiness scoring unless separately validated and approved. Never treat the general population as an interchangeable healthy cohort.

### Evidence gate for each metric

1. Review primary peer-reviewed cohort publications, systematic reviews and authoritative reference datasets. Record the citation and DOI or stable URL, table or model, inclusion and exclusion criteria, cohort size by stratum, sampling bias, study dates, geography, uncertainty and distribution construction. Verify reproducibility, independent clinical review, redistribution license, version and review date before bundling. No reference range is approved by this document.
2. Require compatible units, quantity definition, sensor and acquisition method, posture, time of day, sampling duration, quality criteria and aggregation. For example, never substitute RMSSD for HealthKit SDNN, a brief wearable recording for a 24-hour ECG, ordinary pulse for resting rate, or an overnight sleep measure for sleep including naps without validation. A checklist score needs evidence for the exact instrument and scoring method.
3. Use only documented, validated adjustments for the applicable population. Age and sex variables must match the study definitions. Never infer them from a name, appearance or gender identity. Request optional minimum context locally and explain why. If required details are absent, outside the validated domain or the stratum is too small, suppress that comparison. Do not extrapolate, assume normality or manufacture percentiles from means alone.
4. Bundle reviewed, versioned aggregate tables or coefficients with the app wherever licensing permits. Run eligibility, matching and calculation offline. No user observations, demographic details or comparison results leave the device for this feature. Do not query remote calculators or send analytics. If a valid offline dataset is unavailable, omit the population result.
5. Include provenance and version in the explanation. Preserve the distinction between personal and population data when a reference version changes. Have clinical and accessibility reviewers assess understandable, non-stigmatizing language with people living with chronic illness.

### Acceptance tests for a future implementation

- Use synthetic histories showing improvement with a persistent population difference, worsening within a common population band, insufficient personal observations with valid population evidence, and personal history without a compatible reference.
- Verify boundaries and missing demographic inputs, incompatible sensors, changing devices, time zones, fragmented sleep and naps, missing observations and genuine zero values. Neither view depends on the other being available.
- Reproduce published example calculations and distribution points with independent checks. Reject altered, unsupported or outdated datasets. Verify offline operation with zero outbound traffic, including on source-detail screens.
- Confirm that both comparisons have unambiguous VoiceOver labels and remain distinguishable without color. No diagnosis or readiness penalty may follow solely from population position.
