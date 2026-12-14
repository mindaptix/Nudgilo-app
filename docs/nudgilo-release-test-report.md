# Nudgilo release test report

**Date** 14 December 2026 (IST)  
**Status** Blocked. Release sign-off is withheld.  
**Source under test** `5671c83` plus existing local changes in the arrival screen and version settings, and the Gmail filter fix from this QA run.

## Build and device inventory

| Target | Build and device | Coverage |
|---|---|---|
| Android installed build | 1.0.4 (3), debuggable, RMX3998, Android 16 / API 36, 1080 × 2400, 480 dpi | ADB confirmed signed-in Today, Reminders, and Settings. The Lists marker was not observed on the first pass. |
| Android release candidate | Flutter version 1.0.4+3, application ID `com.kartiksetia.nudgilo` | Gradle completed release signing and produced `build/app/outputs/bundle/release/app-release.aab`. On-device checks used the installed debug build. |
| iOS simulator candidate | 1.0.5 (1), verified from the built application plist, bundle ID `com.nudgilo.nudgilo`, iPhone 18 Pro simulator with iOS 27.2 | Debug simulator build compiled, installed, and rendered the first onboarding screen. [Screenshot](qa-evidence/ios-onboarding-1.0.5.png). Simulator UI control was unavailable for the remaining steps. |
| Physical iOS | Previously paired iPhone SE, unavailable during this run | On-device and locked-screen verification blocked. |
| Historical iOS builds | 16 matching Xcode archives, with version labels from 1.0.0 through 1.0.5 | Metadata inventoried. Historical archives, TestFlight builds, and store-delivered variants were not exercised. |

## Build verification

- Flutter analysis passed and all 12 tests passed on the final source changes, including the Gmail regression.
- Backend tests passed 5/5 on local commit `bb3945a`, including mocked Kryvo routing, reminder persistence, and audio serving.
- The first Android release build failed at resource merging because multiple AAPT2 daemons could not start. Retrying `:app:bundleRelease --max-workers=2` with Android Studio's JDK succeeded, including release lint and signing. This recovered the local build; Play-distributed installation and signing verification remain open.
- Android bundle SHA-256 `47c70cb41bce8b124e03a1bb7e4426466e6684cb97ce3e2e9ea5ba54c7fc564d`.
- The targeted Android Lists retest was not executed because automatic permission review timed out. The first-pass result does not establish a Lists defect.

## Test evidence

| Area | Result | Evidence |
|---|---|---|
| Production reachability | Pass | Public health returned `{"ok":true}`. An empty registration request returned HTTP 422 and the expected validation message. No production account was created. |
| Production voice parsing | Fail | A synthetic reminder submitted to `POST /api/v1/voice/parse` timed out after 25 seconds with zero response bytes. One retry returned HTTP 502 in 8.28 seconds. Provider selection remains unverified. |
| Authentication | Partial | Widget tests covered the account gate after onboarding, session restoration and clearing, and parsing successful sign-up and duplicate-email responses. Android reached Home with its existing session. Fresh registration, real sign-out and re-login, and expired-session behavior remain unverified. |
| Reminder storage and calendar deduplication | Partial | Automated checks verified installation-local persistence and updating an imported calendar reminder without duplicating its stable ID. Same-device account switching remains a source-confirmed gap. |
| Voice entry and foreground reminders | Partial | Automated tests covered denied microphone access, typed fallback, the stop command, and foreground announcement scheduling. Live AI provider routing and native delivery were not established by these tests. |
| Responsiveness | Partial | A constrained keyboard-layout widget check passed. Device orientation, larger accessibility text, and tablet layouts remain open. |
| Gmail | Defect reproduced, fix verified in regression test | The Android build rendered a TestFlight email and a promotional email as bookings. The candidate now requires a travel or lodging term and evidence of a booking in the subject. The regression test checks both false-positive examples and valid examples. Live retest on the fixed artifact is required. |
| Calendar, meeting links, Settings and connected-app UI | Partial | Calendar deduplication passed in tests. Live OAuth, actual event times, join destination, Outlook removal, and the previously reported ListTile assertion require a device walkthrough on the candidate. |
| Notifications and scheduled speech | Blocked on physical verification | Still requires alarm permission and delivery checks with the app foregrounded, backgrounded, and locked, plus Ring/Silent scenarios on the physical iPhone. The historical lead-time, iOS Settings navigation and silent notification reports remain pending device retest. |

## Open issues and recovery owners

| Owner | Blocker and recovery plan |
|---|---|
| Mobile and backend maintainers | Implement in-app account deletion with authenticated deletion, session revocation, and a defined treatment for account-owned reminders. Verify using a disposable test account. [Apple account-deletion guidance](https://developer.apple.com/go/?id=ar-ad-support) |
| Mobile maintainer | Isolate local reminders and connected-app state by signed-in account. Decide how to handle legacy installation-only records whose owner cannot be established. Test sign-out, account switching, and pending alarms with two accounts on one device. |
| Device owner and mobile QA | Reconnect and unlock the iPhone SE for physical testing. Verify scheduled speech, timing, notification sound, permission recovery, and foreground/background/locked delivery on the actual candidate. |
| Release owner | Confirm the intended iOS marketing version and archive number against the latest approved App Store version. Verify distribution signing, Play App Signing OAuth fingerprints, release OAuth behavior, required declarations, and store-delivered variants. |
| Android build owner and QA | Verify the signed artifact through an approved internal distribution channel or a separate test installation. Keep the existing debug installation and its data intact. |
| QA account owner and backend maintainer | Provide disposable Nudgilo and consented Google QA accounts seeded with future calendar events, meeting links, valid bookings, and unrelated mail. Run account and integration tests on both release builds. Check production voice transcription and parsing with a synthetic reminder, then confirm the provider used from server evidence. |
| Backend operations | Correlate the live parse timeout with PM2 and upstream provider timing. Check the configured endpoint and provider credentials on the server without exposing secrets, then retest for a valid parsed reminder and measure response time. |
| Mobile QA | Repeat installation, the onboarding and permission flow, sign-in, reminder creation and status changes, checklist use, error recovery, and layout checks on the fixed artifacts before signing off. |

## Release decision

**No pending functional gaps** cannot be confirmed. No store publication is authorized by this report. The fixed Gmail filter and passing automated checks do not substitute for end-to-end device and production verification.

## Android-first follow-up

- Verified **Lists** on the RMX3998 Android 16 phone running the already installed debug build 1.0.4 (3). On-screen evidence showed Lists selected and checklist rows with checkboxes. This resolves the earlier inconclusive Lists navigation result. Toggling and persisting a checklist item remain unverified.
- Rebuilt the current APK with `flutter build apk --debug --no-pub`. A non-streaming ADB retry installed it on the RMX3998 without clearing its data. The existing session reached Today. The new Gmail previews did not show the previously observed false positives on that first Home view. A controlled live sync with known booking test messages remains open.
- Opened the manual Create Reminder form on the updated phone build. The wireless transport disconnected again before submission and alarm tests. The device owner can recover by connecting the RMX3998 over USB, keeping it unlocked, and authorizing USB debugging.
- Production voice parsing returned HTTP 502 again in 6.83 seconds. Backend operations owns tracing the request and confirming successful parsing with a synthetic reminder. No production reminders were created by the probe.
- Existing Gmail items previously imported into reminders were still visible on the installed build. The new filter applies to future Gmail fetches. It does not delete saved reminders. Validate a fresh Gmail sync on the new APK.
- The Android 37 emulator finished booting. Streaming installation stalled. The non-streaming retry transferred the APK but did not report completion during the test window. Automatic approval review timed out for the final device-status check, so fresh-install onboarding remains unverified.
- iOS testing was deferred at the user's request. Android sign-off remains blocked pending fresh-install onboarding, live authentication and OAuth, reminder submission and playback, and the open functional blockers above.
