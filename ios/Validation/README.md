# Native validation and personal testing

## What runs for free

The repository was public at validation time. [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions) makes standard GitHub-hosted runners free for public repositories. The workflow uses the standard macos-26-intel label and skips private repositories. It requests read-only contents access, never signs, and uses no paid larger runners, caches, uploaded artifacts or deployment steps. Keep the repository public only if appropriate for the project. A change to private visibility should stop builds until the cost decision is revisited.

Pushes touching the iOS files on the prototype branch and pull requests from other branches run the checks. The draft PR from this same branch uses its push check to avoid a duplicate build. Manually dispatching a workflow generally requires it to be on the default branch.

The job runs the Swift package tests against native CryptoKit, builds the app for a generic simulator and launches synthetic check-ins on the runner's disposable simulator. It checks the configured read entitlement and purpose string. An unsigned build cannot establish provisioning or prove that HealthKit will return samples. Debug preview arguments are simulator-only. No real records or secrets belong in CI. Public job logs contain encoded synthetic captures. To recover them from a downloaded plaintext job log, run `python3 ios/Validation/extract.py job.log screenshots`. This avoids metered artifact storage.

## Shortest personal install route

1. Borrow a trusted Mac with Xcode supporting the iPhone’s iOS version. Use a separate macOS user account. Download the prototype branch, unzip it, then open ios/Giorno.xcodeproj. Use the app scheme, not Package.swift.
2. Add your own Apple Account under Xcode → Settings → Accounts. In the Giorno target’s Signing & Capabilities, enable automatic signing, choose your Personal Team and replace app.giorno.prototype with a unique reverse-domain identifier. Keep HealthKit enabled. Never send credentials, provisioning profiles or private keys to a collaborator or CI.
3. Connect the unlocked phone by cable. Trust the Mac and enable Developer Mode under Settings → Privacy & Security if prompted. Select the phone as Xcode's destination and press Run. Accept any developer trust prompt. Start with fictional manual entries and leave Apple Health switches off on a phone containing real data during validation.
4. Keep the same bundle identifier and team for reinstalls. Personal provisioning expires after seven days. Rebuild and reinstall from Xcode to continue. Avoid uninstalling the app with unexported records. Remove your Apple Account and local developer credentials from borrowed equipment after use.

Apple lists [HealthKit as available to Apple Developers](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) and documents [Personal Team limits](https://developer.apple.com/support/compare-memberships/). A simulator product cannot be installed on iPhone. TestFlight would avoid weekly personal signing but requires program membership and a separate authorized distribution process. No membership purchase or distribution is part of this phase.

## Physical test plan before relying on the prototype

Use dedicated passcode-protected test phones and synthetic Health fixtures only.

- With a valid profile, confirm the signed app has com.apple.developer.healthkit. Request each read type separately, deny one and revoke another. Confirm no write prompt, no fabricated zero values and no Apple Health records in a decrypted manual archive. Exercise launch, foreground return, observer delivery and deletion. No background-delivery entitlement is requested.
- Check interrupted sleep around midnight, naps, time-zone changes and missing metrics. Verify a check-in survives a restart without network. Compare large text, VoiceOver and the smallest supported iPhone.
- Inspect complete protection on the journal and encrypted archive after multiple atomic replacements. Verify backup exclusion on the private and Documents directories, app switcher masking, device lock and unlock, low disk and interrupted writes. Unreadable journals must remain untouched.
- Copy a synthetic encrypted archive over Finder to a second device and keep the recovery code separately. Verify wrong codes, truncation, modified ciphertext, duplicate and conflicting entries, cancellation and counts after a fresh launch. Do not retire the source phone until the second copy has been checked.

## Storage and archive review

The journal is JSON under Application Support/Private, protected by the device passcode and complete file protection. It is readable to the unlocked app. The containing directories are marked for system backup exclusion and replacements use atomic, protected writes. Files in Documents are visible to Finder. Only encrypted exports are written there. HealthKit values are queried into memory and never serialized in the journal. UserDefaults contains metric preferences.

Each export creates an independent 256-bit random key. AES-GCM authenticates the version header and ciphertext. The separately displayed code is the entire key, with no escrow. Do not copy it to a cloud clipboard or store it beside the archive. The app cannot recover a lost code. Validation checks the format, authentication tag, size, journal version, IDs, intervals and rating ranges before confirmation. A matching ID with different content rejects the entire merge. Existing records are never overwritten by restoration. Temporary in-memory plaintext, full-file rewrites and the absence of independent key recovery remain limitations. Validate protection and export behavior on hardware before using real information.
