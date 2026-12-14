# Giorno for iPhone • Phase 2 prototype

![Design study with fictional examples](Design/Preview.png)

This is a layout study, not a simulator capture. The SwiftUI views adapt to system text sizes and use native navigation. The actual sleep tile shows measured duration without an illustrative bar chart. The app starts empty. No accounts, network requests, remote fonts, telemetry, subscriptions, cloud containers or Shortcuts are required. The web app runs separately and has no connection to this prototype.

## Review flow

1. In **Today**, tap Quick log. Choose any one rating, a note or a sleep interval. Save. A blank rating remains unknown. Tap a selected rating again to clear it. Pain and fatigue can be zero. Log again as the day changes.
2. In **History**, tap a check-in to edit its values, date or time. A check-in retains its original time zone. Changing the check-in time does not move its independent sleep interval. Save replaces that ID. Cancel leaves the original untouched.
3. In **Settings**, enable only desired Apple Health types. Each switch requests read access independently. These are local preferences, not proof of authorization. Disable a switch to stop querying and clear that reading. System permissions remain under the user's control in Health.
4. Try backup and restore with fictional entries on test devices only. Do not depend on this prototype as the sole copy of any data.

## What runs locally

- Today uses the most recent non-missing self-reported energy. Prior calendar days get equal weight in the 30-day baseline once three days have energy ratings. No inferred medical readiness or crash-risk claims.
- Apple Health provides today's latest resting heart rate and SDNN in milliseconds. Sleep looks back 36 hours before local midnight. Only asleep stages and unspecified asleep intervals count. Duplicate or overlapping intervals, including manual naps, count once. Gaps up to 90 minutes group fragmented sleep by final waking day without counting awake time. This is a prototype heuristic. Travel currently reassigns sleep to the viewing phone's local waking day. Manual sleep intervals are capped at 24 hours. Review source conflicts and day reassignment before release.
- Launch, foreground return, significant time changes and active observer notifications request fresh snapshots. Old responses cannot overwrite newer snapshots. Missing or inaccessible readings stay empty. No system background delivery, persistent HealthKit cache, long-term Health history, write access or Watch app. A future historical view can use anchored queries if necessary.
- A versioned Codable journal in private Application Support uses atomic replacement, complete iOS Data Protection and a backup-excluded directory. Only switch preferences use UserDefaults. Unknown or corrupted versions block writes. The 16 MiB prototype rewrites the file on the main actor. This choice keeps the prototype small. Move to protected Core Data before large histories or web migration. No device key is needed for file protection. HealthKit readings remain in memory. A privacy overlay covers inactive screens, subject to on-device verification.

## Device replacement rehearsal

Create a backup in Settings and record the separate random code immediately in a secure offline location. Each export uses a fresh 256-bit key and authenticated AES-GCM encryption. The code is the key. Anyone with both can read the archive. There is no account reset or escrow. The app does not persist this key, use a synchronizing keychain or send it anywhere. Do not copy it into cloud notes.

Connect the unlocked test phone to a trusted Mac via cable. In Finder, select the phone, then Files → Giorno. Copy the matching .giorno archive to offline storage outside cloud folders. The shared Documents folder holds encrypted exports only. The live journal is private. For a replacement phone, install the app, copy that file into Giorno through Finder, refresh the list and enter its code. Check the count and confirm. Identical IDs are skipped. A conflicting edit blocks the whole restore. New entries are committed atomically. Verify on the new phone before relying on the copy. Reauthorize available Apple Health data separately. No automated web migration, iCloud synchronization or direct phone pairing is included.

## Engineering verification

Open Giorno.xcodeproj in Xcode 16 or later on a Mac. Select an iOS 17+ simulator. The Debug canvas in App/Giorno.swift contains a synthetic preview. Build without signing first. For a physical phone choose an authorized development team, replace the placeholder bundle ID with an available App ID, and verify HealthKit capability and provisioning. No signing identities or paid CI included.

```sh
cd ios
swift test
xcodebuild -project Giorno.xcodeproj -scheme Giorno -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

The package tests Core separately from the iPhone app. On Linux the archive test requires SWIFT_CRYPTO_PATH pointing to a local apple/swift-crypto checkout (tested with 3.6.1). Apple platforms use built-in CryptoKit. No external dependency is linked into the iPhone app.

### Release blockers and device checks

- Compile and run in Xcode. Verify a fresh empty launch, a one-rating save, relaunch, edit, cancel, denied access and airplane mode. Check VoiceOver, large type, contrast, keyboard and small screens. The light design uses native system fonts. Dark mode and a production icon remain open.
- On dedicated test phones using synthetic Health data, exercise each permission separately, revoked access, observer updates, deletions, locked-device retry and day rollover. Verify wrist sleep stages, naps, DST and competing sources. Background refresh while terminated is outside this build.
- Inspect protection and backup exclusion after rewrites, lock the phone, inspect app-switcher snapshots and test low disk. Rehearse Finder transfer and restore on a second phone, wrong code, tampering, interrupted writes and conflicts. Validate privacy manifest and disclosure requirements before distribution. Add recovery-key verification, accessibility review, data erasure controls and safe export cleanup.
- Later scope includes more symptom types, PEM, pacing, medication reminders, questionnaire permissions, optional migration and a user-reviewed readiness model. Keep the original web app intact. No production data is needed for these checks.
