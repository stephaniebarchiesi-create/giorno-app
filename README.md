# Giorno

A health and wellness companion for people living with chronic illness, fatigue, irregular sleep and fluctuating symptoms.

## Permanent design principle

**Maximum insight with minimum user effort.**

Giorno should be useful even when someone has no energy to log. A person who opens the app after weeks away should see what changed, which measurements support that interpretation and what remains uncertain. They should never face a backlog of tasks. These requirements take priority over adding features.

- **Let the device do the work.** With permission, read Apple Health automatically and retrieve available history on return. Show useful local information while refreshing. Respect revoked access. Explain unavailable data without repeatedly asking for permission.
- **Keep manual logging optional.** Never require a check-in, a completed questionnaire or a daily visit for available insights. Keep quick, editable check-ins for people who want to add context. One item is enough.
- **Work with gaps.** A missing measurement is unknown. Do not turn silence into zero, poor adherence or a low score. Keep observable findings available independently and communicate the dates, coverage and uncertainty.
- **Separate the comparisons.** Show a person's own trends and, where evidence permits, a distinct comparison with a method-compatible healthy reference group. Neither establishes a diagnosis.
- **Respect limited energy.** Lead with one clear takeaway. Offer detail on demand. Support large text, VoiceOver, clear contrast and simple controls. No streaks, guilt, missed-day counters, compulsory reminders or catch-up tasks. Any reminders must be explicitly chosen, neutral and easy to silence.
- **Keep health information local.** The native app should work offline without an account. Avoid transmitting measurements or adding services to provide insights.

## How to review a change

Ask whether it makes Giorno more useful with less work on a difficult day. Test it without manual entries, with incomplete readings, and after weeks away. A proposal that adds recurring obligations or displaces these priorities should be redesigned or deferred.

See the [analysis roadmap and acceptance criteria](HEALTH-ANALYSIS-ROADMAP.md), [native prototype](ios/README.md) and [build and device validation](ios/Validation/README.md). The current prototype supports today's readings and optional check-ins. Historical HealthKit catch-up, automatic longitudinal insights and population comparisons are release goals. The existing web app remains separate.

## Phase 2.1 • Actual simulator captures

[![Today, Quick log and History on an iPhone Air simulator](screenshots/Giorno.jpg)](screenshots/Giorno.jpg)

[Today](screenshots/Today.jpg) · [Quick log](screenshots/Editor.jpg) · [History](screenshots/History.jpg)

These are iPhone Air simulator screens with synthetic manual entries and no HealthKit samples. The two unsigned Debug builds used Xcode 26.6 and passed all 13 Swift tests on GitHub-hosted macOS 26. The application source was identical across runs.

- [Intel run at d83f79b](https://github.com/stephaniebarchiesi-create/giorno-app/actions/runs/49348801265) provided Today. The History capture on this run showed a launch placeholder.
- [Apple silicon run at a813e45](https://github.com/stephaniebarchiesi-create/giorno-app/actions/runs/49348114352) provided Quick log and History. A simulator notification obscured Today in that run.

Both disposable simulators logged a system data migration failure during boot before the application was installed. Both subsequently installed and launched the prototype. Capture timing is approximate. Inspect images before treating them as visual evidence. GitHub also warned about the checkout action's deprecated Node runtime. No Giorno data migration took place. The simulator results do not establish physical device protection or HealthKit permission behavior.

[Personal installation and device checks](ios/Validation/README.md) · [Download prototype branch](https://github.com/stephaniebarchiesi-create/giorno-app/archive/refs/heads/phase2/native-prototype.zip)
