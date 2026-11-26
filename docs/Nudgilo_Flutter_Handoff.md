# Nudgilo · Flutter Developer Handoff (Hinglish)

> **"A little nudge. Right on time."**
> Ye document Flutter developer ke liye hai. Har screen ka purpose, layout, states, actions aur Flutter mein kaise banana hai, sab yahan hai.
> Interactive prototype: `nudgilo-prototype.html` (browser mein kholo, left side se har screen dekh sakte ho). **Pixel values ka source of truth prototype hai** — doubt ho to wahan inspect karo.

---

## 0. Folder mein kya hai

```
Nudgilo Brand/
├── nudgilo-prototype.html        ← poora clickable prototype (17 screens/states)
├── nudgilo-ui.html               ← purana v1 UI (sirf reference)
├── assets/                       ← Flutter project root mein as-is copy karo
│   ├── brand/                    ← app icon, logo marks, adaptive icon, splash reference
│   ├── icons/                    ← 40 line icons (SVG, 24×24, stroke 1.9)
│   ├── illustrations/            ← 22 cartoon SVGs (category art + mascot "Nudgi")
│   └── preview.html              ← saare assets ek page pe dekhne ke liye
├── flutter_starter/
│   ├── lib/theme/nudgilo_tokens.dart   ← colors, radius, spacing, text styles, category enum
│   ├── lib/models/reminder.dart        ← Reminder model + AI parse JSON model
│   └── pubspec_snippet.yaml            ← packages + assets + launcher icon + splash config
└── docs/Nudgilo_Flutter_Handoff.md     ← ye file
```

---

## 1. Product kya hai

### Problem
Log reminder lagana bhool jaate hain, kyunki form bharna boring hai. Aur reminder aa bhi jaaye to **sahi context** nahi hota:
1. **Meeting yaad hai, par ready hona bhool jaate hain.**
2. **Jagah chhodte waqt saamaan bhool jaate hain** (bus/train/flight/hotel mein charger, wallet, key card).
3. **Travel khatam hone ya hotel checkout se pehle packing bhool jaate hain.**

### Solution
User mic dabata hai aur **Hindi / English / Hinglish** mein bolta hai. AI usse ek ya **multiple** reminders banata hai (time, kis cheez ka, kitni der pehle, checklist). Time pe app **English mein bolke** nudge karti hai, aur user ek tap (ya voice) se jawab deta hai: **I'm getting ready / Snooze / Done**.

### v1 scope (pehle ye banao)
| v1 mein | Baad mein (Labs / v2) |
|---|---|
| Voice se time-based reminder (single + **multiple ek sentence mein**) | Jagah chhodne pe reminder (location + motion) |
| Meeting se pehle full-screen alert (ready/snooze/done) | Bus late ho to arrival time auto-adjust |
| Travel & hotel belongings checklist | Sensor se "seat se uthna" detect karna |
| Manual create/edit | WhatsApp, Notion, Todoist integrations |
| Google Calendar + Slack + Gmail integrations | Outlook, Teams, Zoom deep integrations |

**Product rule:** Location/sensor wali feature ko kabhi "reliable" promise mat karo. Wo hamesha **Labs** label ke saath, opt-in, aur feedback (👍/👎) ke saath aayegi.

### Language rule
- User **kisi bhi** language mein bol sakta hai (Hindi, English, Hinglish).
- App ka **UI, confirmations aur spoken alerts English** mein (v1).

---

## 2. Core scenarios (test cases bhi yahi hain)

| # | User bolta hai | App kya karti hai |
|---|---|---|
| A | "Meri aaj 10 baje Rahul ke saath meeting hai. 10 minute pehle remind kara dena." | 1 reminder · Meeting · Today 10:00 · nudge 9:50 |
| B | "Mujhe 7 baje utha dena, aur 10 baje meri Alex ke saath meeting hai." | **2 reminders**: Wake-up (7:00 AM tomorrow, alarm) + Meeting with Alex (AI poochta hai today ya tomorrow) |
| C | "Bus mein charger laga raha hoon. Meri bus 5 baje pahunchegi, 10 minute pehle yaad dila dena charger aur wallet bag mein rakhna hai." | AI poochta hai **5 AM ya 5 PM** → Travel · nudge 4:50 · checklist Charger, Wallet |
| D | "Kal 11 baje hotel se checkout hai. Charger, wallet aur key card check karwa dena." | Hotel · Tomorrow 11:00 · lead = user default (15 min) · checklist |
| E | (Labs) Phone 6 ghante still tha, user utha aur 40 m move kiya | "Got your charger before you go?" + feedback |

---

## 3. Design system

Saare values `flutter_starter/lib/theme/nudgilo_tokens.dart` mein ready hain.

### 3.1 Colors
| Token | Hex | Kahan use |
|---|---|---|
| `brandDeep` | `#2001BE` | Splash bg, logo indigo (**exact match**, change mat karna) |
| `brand` | `#2D10D2` | Primary button, active tab, links |
| `brandSoft` | `#EEEAFF` | Soft buttons, AI-fill banner |
| `ink` / `ink2` / `muted` | `#16132E` / `#4A4664` / `#8A86A0` | Text levels |
| `line` | `#ECE9F4` | Borders |
| `canvas` | `#F7F6FB` | Screen background |
| **Meeting** | `#5B3DF5` / bg `#EFEBFF` | Meeting reminders |
| **Travel** | `#F2603D` / bg `#FFEDE6` | Bus/train/flight |
| **Hotel** | `#0E9F9A` / bg `#DCF5F2` | Hotel/checkout |
| **Personal** | `#E8970C` / bg `#FFF3D9` | Baaki sab |
| **Wake-up** | `#2F80ED` / bg `#E3EEFF` | Alarm / uthna |
| **Done / Labs** | `#17A06A` / bg `#E0F6EB` | Completed, Labs features |
| AI gradient | `#5B3DF5 → #A23DF5 → #FF4FA3` | Mic FAB, voice orb, avatar |

**Rule:** Reminder ka category color poore reminder mein follow karta hai — card left border, tag, thumbnail bg, Create screen ka Save button.

### 3.2 Typography
Font: **Plus Jakarta Sans** (`google_fonts` ya TTF bundle). Headings mein negative letter-spacing.
| Style | Size / Weight | Use |
|---|---|---|
| display | 29 / 700, ls -1 | Onboarding titles |
| h1 | 24 / 700, ls -0.7 | Screen titles ("Good morning ☀️", "Reminders") |
| h2 | 19 / 700 | Card titles |
| h3 | 16 / 700 | Section headers |
| body | 14 / 500, lh 1.55 | Paragraphs |
| label | 12.5 / 600 | Chips |
| caption | 11.5 / 500 | Meta text |
| eyebrow | 10.5 / 800, ls 1.2, UPPERCASE | Small labels |
| clock | 76 / 700, ls -3 | Alert screen time |

### 3.3 Spacing, radius, sizes
- Page padding **22**, card padding 16–20.
- Radius: chip 12 · card 18–24 · hero card 28 · bottom sheet 30 (top).
- Button height **54** (radius 18) · chip height **34** · bottom nav **92** · mic FAB **64×64** (radius 22, upar 28px utha hua).
- Reference frame: **390 × 844** (iPhone 14). Responsive ke liye `LayoutBuilder` se padding same rakho, content stretch.

### 3.4 Motion
- Screen transition: fade + 10px slide up, **380 ms**, curve `Cubic(.22,.8,.25,1)`.
- Toggle/chip: 200 ms.
- Checklist tick: scale pop 300 ms.
- **Reduce motion** setting on ho (`MediaQuery.disableAnimations`) to sab looping animations band.

### 3.5 Components (reusable widgets banao)
| Widget | Variants / notes |
|---|---|
| `NButton` | primary (brand), soft (brandSoft), white (dark screens pe), glass (white 12% + blur), ghost |
| `NChip` | default / selected (brand fill) / dashed ("+ suggestion") |
| `NTag` | category color text on light bg, uppercase 10.5 |
| `NToggle` | 50×30, brand ya green (Labs) |
| `NSegmented` | grey track `#EDEBF5`, selected white pill |
| `ReminderCard` | time column (50px) + card: thumbnail (52px illustration on category bg) + title + meta (🔔 nudge time · items · source chip) + tag + round check button |
| `HeroNextCard` | gradient card, "UP NEXT · in 19 min", title, time, nudge time, 2 buttons, illustration right side |
| `BottomNav` | Today · Reminders · [Mic FAB] · Lists · Settings |
| `NBottomSheet` | grab handle 40×5, radius 30 |
| `NToast` | dark ink, green check, bottom 96px, 3.2s |
| `AppTile` | integration ka colored rounded tile (asli logo baad mein) |

---

## 4. Illustrations & icons

### Kaise use karein
```dart
SvgPicture.asset('assets/icons/ic_bell.svg', width: 20,
  colorFilter: const ColorFilter.mode(NColors.brand, BlendMode.srcIn));

SvgPicture.asset(ReminderCategory.meeting.illustration); // multi-color, colorFilter MAT lagao
```
- **Icons**: single color, `#16132E` stroke. `colorFilter` se recolor karo.
- **Illustrations**: multi-color, as-is use karo. viewBox 120×120 (square), kisi bhi size pe scale.

### Illustration list
| File | Kahan dikhta hai |
|---|---|
| `ill_meeting(.svg/_bg)` | Meeting card thumbnail, Home "Up next" hero, Alert ring ke beech, Onboarding slide 2 |
| `ill_travel_bus` | Travel thumbnail, Arrival alert bottom, voice sample |
| `ill_hotel` | Hotel thumbnail, Checklist hero (hotel), Home tile |
| `ill_personal` | Personal thumbnail (shirt on hanger) |
| `ill_wake_up` | Wake-up thumbnail (alarm clock + sun) |
| `ill_suitcase / _yellow / _done` | Travel checklist hero, Home travel tile, Onboarding 3; `_done` = 100% packed |
| `ill_charger` | Leaving alert (Labs) |
| `mascot_happy/wave/talk/cheer/sleep` | **Nudgi** mascot — light bg pe |
| `mascot_*_light` | Dark bg (voice, alert) ke liye lighter body |

`*_bg` variants mein light circle background already hai (alert ring, hero jaise jagah pe).

### Mascot moods ka matlab
| Mood | Kab |
|---|---|
| wave | Permissions screen, Voice idle |
| talk | AI bolta hai (voice bubble avatar), Onboarding 1 |
| cheer | "I'm getting ready" / "Done" success |
| sleep | Snoozed, empty list |
| happy | Generic |

### Animations (prototype mein CSS hai, Flutter mein recreate karo)
- **bob**: element 4px upar-niche, 1.8s loop (Hi bubble, key card, mascot ka dot).
- **wave arm**: mascot ka right arm −14° rotate, 1.2s loop.
- **wiggle**: alarm clock ±6° shake, 1.4s.
- Simple tarika: SVG ko `AnimatedBuilder` + `Transform.translate/rotate` mein wrap karo (poori image pe). Detailed part-animation chahiye to baad mein **Lottie** banwa lena.

### Brand assets
| File | Use |
|---|---|
| `app_icon_1024.png` | iOS/Android launcher icon (flutter_launcher_icons) |
| `android_adaptive_foreground.png` | Adaptive icon foreground, bg `#2001BE` |
| `logo_mark_white.png` | Splash (flutter_native_splash) on `#2001BE` |
| `logo_mark_indigo.png` | Light backgrounds (onboarding header, about) |
| `splash_reference.png` | Splash ka approved design reference |

> ⚠️ Integration tiles (Google Calendar, Slack, Gmail…) prototype mein sirf **colored placeholders** hain. Production mein har brand ka **official logo unki brand guidelines ke hisaab se** use karo.

---

## 5. Navigation (go_router)

```
/splash
/onboarding            (3 pages, PageView)
/permissions
/home                  (ShellRoute with bottom nav)
   ?tab=today|reminders|lists|settings
/voice                 (fullscreen modal, dark)
/reminder/new          /reminder/:id/edit
/alert/:id             (fullscreen; notification full-screen intent se bhi open)
/arrival/:id           (travel alert — actually notification UI, app mein preview)
/checklist/:id         (ya /checklist/template/travel|hotel)
/labs/leaving/:id
/integrations
/integrations/:appId
```

Flow: Splash (1.8s) → Onboarding → Permissions → Home. Dobara open pe seedha Home.

---

## 6. Screen-wise specs

> Har screen ke liye: **Kya hai · Layout (upar se niche) · States · Actions · Data · Edge cases · Flutter notes**.

---

### S00 · Splash
- **Kya hai:** Brand reveal.
- **Layout:** Full `#2001BE` bg. Center: logo mark (150px) → "Nudgilo" (40/700, white) → tagline "A little nudge. Right on time." (15, `#C2B6FF`). Bottom 70px: 3 dots loader.
- **Motion:** logo scale 0.6→1 (800ms), wordmark aur tagline 150ms/300ms delay se rise.
- **Actions:** 1.8s baad auto next; tap = skip.
- **Flutter:** Native splash (`flutter_native_splash`) same color + white mark rakho taaki jump na dikhe; phir ye animated splash.

---

### S01 · Onboarding (3 slides)
- **Layout:** Top: small logo (34px) + "Skip". Art card (height 400, radius 32, slide-specific gradient). Title (display) + body. Bottom: pager dots (active = 26px wide pill) + "Next →" / "Get started".
- **Slides:**
  1. **Just say it. We'll remember.** — violet→pink gradient, user bubble (Hinglish) + mascot (talk) + AI bubble "Done. I'll remind you at 9:50 AM".
  2. **A heads-up, right on time.** — amber→peach, meeting illustration + mini alert card (I'm getting ready / 5 min).
  3. **Leave on time. Leave nothing behind.** — teal→blue, checklist card (3/4 checked) + suitcase.
- **Actions:** Swipe ya Next. Skip → Permissions.
- **Flutter:** `PageView` + `AnimatedContainer` dots.

---

### S02 · Permissions
- **Layout:** Mascot (wave, 100px) → "Let Nudgilo nudge you." → line: "We only ask for what makes reminders work…" → 4 rows (icon tile + title + reason + toggle):
  | Permission | Default | Reason copy |
  |---|---|---|
  | Notifications | ON | So nudges reach you even when the app is closed. |
  | Alarms & reminders (exact alarm) | ON | Lets nudges ring at the exact minute. |
  | Microphone | ON | Speak your reminders. You can always type instead. |
  | Location `LABS` | OFF | Optional. Try "leaving a place" nudges. |
- Sticky bottom: **Continue →**, "Maybe later".
- **Actions:** Toggle ON = actual system permission request (`permission_handler`). Continue → Home.
- **Edge cases:** User deny kare → toggle wapas OFF + chhota inline text "Turn on in Settings" + button jo `openAppSettings()` khole. Mic deny → voice FAB dabane pe Create screen (typing) khule.
- **Android:** `POST_NOTIFICATIONS` (13+), `SCHEDULE_EXACT_ALARM`/`USE_EXACT_ALARM` (12+ — Settings page pe bhejna padta hai), `USE_FULL_SCREEN_INTENT` (14+ ke liye special access).

---

### S03 · Home — Today tab
- **Layout (scroll):**
  1. Header: date ("Thursday, 26 Nov") + "Good morning ☀️" (time ke hisaab se morning/afternoon/evening) + avatar (AI gradient, notification dot).
  2. **Up next hero card:** label "UP NEXT · in 19 min", title, 🕐 event time, 🔔 "Nudge at 9:50 AM", buttons **Preview alert** / **Edit**, right side category illustration.
  3. **Sync strip:** connected app tiles stacked + "Synced with 3 apps · 2 new from Calendar · 2 from Gmail" + green live dot → Integrations.
  4. **Just say it** horizontal carousel: 4 sample cards (Meeting, Bus, **Multiple 2-in-1**, Hotel). Tap = voice flow us sample ke saath.
  5. **Today timeline:** `ReminderCard` list, time sorted. Source chip (e.g. 📅 Calendar, # Slack, ✉ Gmail).
  6. **Before you leave:** 2 gradient tiles — Travel essentials (coral, suitcase) / Hotel checkout (teal, hotel).
  7. **Labs card:** "Leave-behind detection · LABS" dashed green border → Leaving screen.
- **Bottom nav** + center **Mic FAB** (AI gradient, ping ring animation).
- **Actions:**
  - Card ka circle → done toggle (strike-through + 55% opacity) + toast "Done. One less thing on your mind."
  - Card tap → us reminder ka alert preview (travel+items ho to Arrival alert).
  - Mic FAB → Voice (idle).
- **States:** No upcoming today → hero hide, ek friendly card dikhao ("All clear for today ✨" + mascot happy). Naya save hua reminder → card pe 1.8s highlight pulse + scroll into view.
- **Data:** `reminders where date == today`, next = pehla upcoming `eventAt > now`.

### S03b · Reminders tab
- Header: "N upcoming" + "Reminders" + ➕ (Create).
- Segmented: **Upcoming / Done / All**.
- Groups: Today, Tomorrow · Fri 27, aage dates.
- Empty: mascot (sleep) + "All quiet here. Tap the mic and just say it."

### S03c · Lists tab
- Travel/Hotel tiles, "Attached to reminders" (jin reminders mein items hain), Templates (Gym bag, Flight day, Office) with ➕.

### S03d · Settings tab
- **Connected apps:** connected rows (tile + "Synced 2 min ago" + chevron) + "Connect more apps".
- **Voice:** I speak in → *Hinglish* (Auto/Hindi/English/Hinglish) · Nudges speak in → *English* · Assistant voice → *Aria*.
- **Defaults:** Default heads-up (10 min) · Snooze length (5 min) · Quiet hours 11 PM–6 AM (travel alerts allowed) toggle.
- **Labs `EXPERIMENTAL`:** Leave-behind detection (off) · Arrival time updates (off).

---

### S04 · Voice capture ⭐ (sabse important)
Dark full-screen (`NColors.voiceBg`). Top bar: ✕ close · language pill ("Auto-detect" / "Hinglish" green dot) · ✏️ type instead (→ Create).

**States (state machine):**
```
idle → listening → understanding → (clarify?) → confirm → saved
                ↘ error (no speech / network) → idle
```

1. **idle**
   - Mascot (wave, light) right side, "TAP THE MIC AND SPEAK", "What should I remind you about?".
   - Sample cards (illustration + label + quote) — tap = sample run.
   - Bottom: orb 120px (AI gradient, mic) + flat waveform + hint "Hindi, English or Hinglish — all good."
2. **listening**
   - "● LISTENING…" + **live transcript** (24/600 white), words fade in, important words (time, naam, items) **pink highlight** `#FFB1D8`.
   - Orb with 3 ripple rings + stop ■ icon. Waveform live (mic amplitude se bars).
   - Auto-stop on 1.5s silence; tap orb = stop.
3. **understanding**
   - Status "Understanding…" spinner, transcript chhota (16, dim).
   - **Single reminder:** parsed rows ek-ek karke animate (WHAT / WHEN / HEADS-UP / PACK).
   - **Multiple reminders:** "✨ Splitting into separate reminders…" phir har reminder ek **white card** (left border category color, illustration thumb, "1 · WAKE-UP", title, when).
4. **clarify** (sirf jab ambiguity ho — max **1 sawaal** per reminder)
   - Mascot avatar + white bubble: e.g. "Quick check — is that **5 AM tomorrow** or **5 PM today**?" + "Speaking" indicator (TTS bolta hai).
   - 2 quick answer buttons (white primary + glass). User bolke bhi answer de sakta hai.
   - Multi case: jis card ka answer pending hai us pe "⏳ Needs a quick check".
5. **confirm**
   - Parsed fields with **Edit** (single) / har card pe **✕ remove** (multi).
   - Card pe AI assumption dikhao: "✨ AM guessed from 'utha dena' · tomorrow, since 7 AM has passed".
   - Row: **Also add to Google Calendar** toggle (agar connected).
   - AI bubble (TTS English): "Done — 2 reminders set. Alarm at 7:00 AM tomorrow. I'll nudge you at 9:50 AM tomorrow before your meeting with Alex."
   - Bottom: **Save reminder** / **Save 2 reminders** (white) + **Edit details** (glass, single only → Create prefilled).
6. **saved** → Home pe jao, naye cards highlight, toast "2 reminders saved · first nudge at 7:00 AM tomorrow".

**Edge cases:**
- Kuch samajh nahi aaya → AI bubble "Sorry, I didn't catch a time. When should I remind you?" + mic dobara.
- Past time bola (aaj 8 baje, abhi 9:41) → assume next occurrence + assumption text dikhao.
- Multi mein sab remove kar diye → Save disabled.
- Offline → STT on-device chal sakta hai; parse backend pe hai → "You're offline. Saved as a draft, I'll set it up when you're back." (ya on-device fallback regex parser — v2).

**Flutter notes:** `speech_to_text` (`localeId: 'en_IN'` Hinglish ke liye best; Hindi mein bole to `hi_IN` try karo — Settings ke "I speak in" se). `onSoundLevelChange` se waveform. `flutter_tts` `setLanguage('en-IN')`. Section 8 dekho AI contract ke liye.

---

### S05 · Create / Edit reminder
- **Top bar:** ← back · "New reminder" / "Edit reminder" · mic button (AI gradient → Voice).
- **Scroll content:**
  1. Title input (22/700, placeholder "What's the reminder?"). Voice se aaya ho to banner: "✨ Filled from your voice note — tweak anything."
  2. **Type** grid (5): Meeting · Travel · Hotel · Personal · Wake-up — har tile pe chhota illustration, selected = category color border + shadow.
  3. **When:** chips Today / Tomorrow / Pick date → time wheel (hour · minute (5-min steps) · AM/PM), selected row highlight band.
  4. **Heads-up:** chips At time / 5 / 10 / 15 / 30 min / 1 hr → preview pill "🔔 Nudge at **9:50 AM** · Today" → segmented 🔊 Voice + alarm / 🔔 Notification.
  5. **Checklist:** added items chips (category color, ✕) + suggestions (dashed, type ke hisaab se) + "Add your own item" input.
     - Suggestions: Meeting → Laptop, Notes, Charger · Travel → Charger, Wallet, Tickets, ID card, Headphones, Power bank · Hotel → Key card, Charger, Passport, Wallet, Toiletries · Wake-up → Water, Gym clothes, Vitamins.
  6. **Also send to:** Google Calendar / Slack / WhatsApp chips (not connected → dashed "Connect X" → integration detail).
  7. **Also nudge when I leave `LABS`** toggle (green) — "Uses motion + location. May be imperfect."
- **Sticky bottom:** **Save · nudge at 9:50 AM** (button color = category color).
- **Validation:** title empty → focus + placeholder "Give it a name first ✍️" (coral). Nudge time past mein → inline error "That time has passed — pick a later time."
- **Flutter:** time wheel = `CupertinoPicker` / `ListWheelScrollView` (3 columns).

---

### S06 · Reminder alert (full-screen alarm) ⭐
Dark (`NColors.alertBg`), white text. Lock screen ke upar bhi khulna chahiye.
- **Layout:**
  1. Pill: [logo] "Nudgilo · Meeting".
  2. Clock "9:50" (76px) + date.
  3. **Countdown ring** (200px): progress arc gradient `#FFB1D8→#A996FF`, breathing pulse; center: category illustration (98px, light bg circle) + "09:58" + "UNTIL 10:00 AM". Wake-up (lead 0) mein "rise & shine".
  4. Title "Time to get ready" + message "Your meeting with Rahul starts in 10 minutes." + voice-line pill (jo TTS bol raha hai).
  5. **Integration actions** (agar available): **Join Meet** (green) · **Running late?** (Slack → channel mein "Running 5 min late 🙏" post) · Slack reminder ho to **Open thread**. Ye row ho to layout `compact` (clock 58, ring 150).
  6. Bottom: **I'm getting ready** (white, primary) · **Snooze** / **Done** (glass) · hint "🎤 Or just say 'snooze 5 minutes'".
- **Headlines per category:** Meeting "Time to get ready" · Hotel "Checkout soon" · Travel "Almost time" · Personal "Heads-up" · Wake-up "Good morning ☀️".
- **States:**
  - `ring` → alarm sound + vibration + TTS message (loop har 30s, max 3 baar).
  - `snooze` sheet: 5 / 10 / 15 min (jo event time cross kare wo disabled) → "Snooze 5 min · back at 9:55 AM".
  - `ready` → mascot cheer "You've got this." (status = acknowledged, alarm band).
  - `done` → mascot cheer "All done!" (status = done).
  - `snoozed` → mascot sleep "Snoozed 5 min — I'll nudge you again at 9:55 AM."
- **Voice reply:** alert pe mic auto 5s ke liye sun sakta hai (v1.1): "snooze", "snooze 10 minutes", "done", "getting ready".
- **Flutter / platform:**
  - Android: `flutter_local_notifications` with `fullScreenIntent: true`, category alarm, notification actions (Ready / Snooze / Done) taaki bina app khole bhi kaam kare. Exact time: `zonedSchedule(... androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle)`.
  - iOS: full-screen alarm third-party apps ko normally nahi milta → **time-sensitive notification** + actions. Naye iOS mein Apple ka AlarmKit available ho to evaluate karo (iOS version + entitlement check karna). Critical alerts ke liye Apple entitlement chahiye — v1 mein nahi.
  - Reboot ke baad saare alarms reschedule (`RECEIVE_BOOT_COMPLETED`).

---

### S07 · Arrival alert (travel notification)
Ye actually **rich notification** ka design hai (app mein preview screen).
- Lock-screen style: time "4:50" bada, date.
- Notification card: [logo] NUDGILO · TRAVEL · now → "🚌 You're arriving in 10 minutes" → "Pack up before you get off. Your charger was plugged in at your seat." → checklist items (tick-able, hint "Seat socket") → buttons **5 min** (snooze) / **Open checklist** (coral).
- Trip strip: 🚌 Delhi ——●—— Jaipur · 5:00 AM (92% progress).
- Bottom: bus illustration + "Swipe up to open · Tick items right from the lock screen".
- **Flutter:** Android notification actions se items tick (har item ek action — max 3 actions, isliye "Open checklist" primary). iOS: notification content extension (v2); v1 mein simple actions.
- Sab items tick → toast "All packed. Have a great trip! 🎉" + notification dismiss.

---

### S08 · Travel / Hotel checklist
- **Top:** ← · segmented 🚌 Travel / 🏨 Hotel · ↻ reset.
- **Hero card** (travel coral / hotel teal / all-done green): progress ring (n/total) + tag ("NUDGE AT 4:50 AM" / "ALL PACKED") + title (Bus to Jaipur / Hotel Lumen) + sub (Arrives 5:00 AM · Seat 14B) + illustration right.
- **Groups** (jahan cheezein chhupti hain, uske hisaab se):
  - Travel: *Plugged in* (Charger "At your seat socket", Power bank) · *Pockets* (Wallet, ID card, Ticket) · *Around your seat* (Headphones, Water bottle, Jacket "Overhead rack").
  - Hotel: *Room sweep* (Charging sockets, Wardrobe & safe, Bathroom, Under the bed) · *Must return* (Key card "Drop at reception") · *Essentials* (Wallet, Passport, Laptop).
- Item row: emoji tile + name + 📍 hint + check circle. Checked = green bg, strike-through, pop animation.
- **All done:** green hero + "Everything's with you." card with confetti + nudge auto-dismiss.
- Bottom input: "Add something you always forget…" → "Added by you" group.
- **Data:** checklist reminder ke saath linked (`Reminder.items`), state persist.

---

### S09 · Leaving alert · Labs
Dark green theme.
- Context row: 🧪 LABS · "Train 12958 · stationary 6h 10m".
- Mini map card: seat pulse dot + chips "Standing up", "Moved 40 m" + label "📍 Your seat · charger plugged in 11:40 PM".
- White card (overlapping): charger illustration (worried face) + tag "LOOKS LIKE YOU'RE LEAVING" + "Got your charger before you go?" + 3 item tiles (🔌 Charger, 👛 Wallet, 🎧 Earbuds) + **Got everything** (green) / "I'm not leaving yet".
- **Why now?** explanation (hamesha dikhana zaroori) + "Was this nudge right? 👍 👎".
- **Logic (v2):** stationary > X hours (accelerometer + location stable) → motion spike (stand) + distance > 30–50 m → nudge. Moving vehicle mein GPS speed ko ignore karna, relative seat movement chahiye. "Not leaving" + 👎 = training data.
- **Rules:** opt-in only, battery friendly (significant-change location, no continuous GPS), kabhi reliable promise nahi.

---

### S10 · Connected apps
- Top bar: ← · "Connected apps".
- Hero (blue→indigo→purple gradient): "3 CONNECTED" · "Nudgilo works where you work." · orbiting app tiles.
- Search "Search 40+ apps".
- Groups: **Calendars** (Google Calendar, Outlook, Apple) · **Work & chat** (Slack, Teams, Zoom) · **Travel & mail** (Gmail) · **Messaging** (WhatsApp) · **Tasks & notes** (Notion, Todoist).
- Row: tile + name + one-line value + pill **● Connected** (green) / **Connect** (brand soft).
- Bottom: 🧩 "Don't see your tool?" → Request an integration.

### S11 · Integration detail / connect
- Header: Nudgilo logo ⇄ app tile, name, status pill, description.
- **Not connected:** "What you'll get" (3–4 features) · "Nudgilo will be able to" (permissions list with ✓) · "You'll sign in on X's own page. Nudgilo never sees your password." · sticky **Connect X** (app color).
  - Connect → bottom sheet "Opening X… Pick your account and approve access there." → OAuth → wapas → "X connected 🎉".
- **Connected:** account card ("Work account · Last synced 2 min ago" + Sync) · Settings toggles · Live preview · **Disconnect** (red text).

| App | Settings (connected) | Preview |
|---|---|---|
| Google Calendar | Work calendar ✓ · Personal ✓ · Holidays ✗ · Only events with other people ✓ · Add my voice reminders to calendar ✓ | "Coming up from Calendar" events with nudge times |
| Slack | Send nudges as DMs (9–7 weekdays) · Auto-set status during meetings · Running-late channel (#design-team) · Saved messages → reminders | Slack DM mock (Join Meet / Snooze 5 / Done buttons) + `/nudge remind me at 5 PM…` |
| Gmail | Bus/train/flight tickets · Hotel bookings · Ask before adding (recommended) | "Found in your inbox" cards |

---

## 7. Data & storage
- Model: `flutter_starter/lib/models/reminder.dart` (`Reminder`, `ChecklistItem`, `ParsedReminder`).
- Local-first: **Isar/Drift** mein reminders; alarms local schedule. Backend sirf AI parse + integrations + sync.
- Har save/edit/delete pe: notification cancel → reschedule (`id` stable int hash rakho).
- Timezone: hamesha device local zone (`timezone` package) — travel mein zone change pe reschedule.

---

## 8. AI / Voice pipeline

```
Mic → speech_to_text (on-device) → transcript
    → POST /parse {transcript, now, timezone, locale, user_defaults}
    → Backend → LLM (structured JSON output) → validate → app
    → Voice screen states → Save → local schedule
    → flutter_tts bolta hai spoken_confirmation
```

- **API key kabhi app mein nahi** — sirf backend pe.
- Model: Claude (e.g. `claude-sonnet-5-5` quality ke liye, `claude-haiku-5-5` speed/cost ke liye) — structured JSON output / tool use se schema enforce karo.
- **Output JSON** — `reminder.dart` mein example hai. Key fields: `reminders[]` (multiple allowed), `title`, `category` (meeting|travel|hotel|personal|wake), `date`, `time` (24h), `lead_minutes`, `items[]`, `confidence`, `assumption`, `clarify{question, options[]}`, `spoken_confirmation`.

**System prompt ke rules (summary):**
1. Ek sentence mein jitne alag events hain, utne alag reminders ("aur", "and", "phir", comma).
2. Relative time ko `now` + timezone se resolve karo ("aaj", "kal", "parso", "subah", "shaam", "raat").
3. AM/PM clue: "utha dena/uthna" = morning, "raat" = PM, "subah" = AM. Clue ho to assume + `assumption` text; clue na ho aur dono future possible hon → `clarify`.
4. Agar time aaj nikal chuka → next occurrence + assumption.
5. Lead time na bola → `null` (app user default lagayegi). Wake-up → 0.
6. Items nikaalo ("charger aur wallet" → ["Charger","Wallet"]), Title Case.
7. Title English mein, short: "Meeting with Alex", "Bus arrives — pack up", "Hotel checkout", "Wake up".
8. `spoken_confirmation` English, 1–2 sentences, exact nudge times ke saath.
9. Max **1 clarify** per reminder.

---

## 9. Notifications & alarms checklist
- [ ] Android 13+: `POST_NOTIFICATIONS` runtime permission.
- [ ] Android 12+: exact alarms (`SCHEDULE_EXACT_ALARM` user se, ya alarm-clock app category ho to `USE_EXACT_ALARM` — Play policy check karo).
- [ ] Android 14+: `USE_FULL_SCREEN_INTENT` special access check + fallback heads-up notification.
- [ ] Notification channels: `alarms` (max importance, alarm sound), `nudges` (high), `sync` (low).
- [ ] Actions: Ready / Snooze / Done — background isolate mein handle, DB update.
- [ ] Boot pe reschedule; battery optimization exemption ka gentle prompt (sirf zarurat pe).
- [ ] iOS: 64 pending local notifications ki limit → sirf next ~50 schedule, baaki app open/background fetch pe.
- [ ] Quiet hours respect (travel alerts allowed).

---

## 10. Integrations (backend zaroori)
| App | Auth / scopes (approx) | Kya karna hai | Dhyan |
|---|---|---|---|
| Google Calendar | Google Sign-In, `calendar.readonly` (+ `calendar.events` agar two-way) | Events → auto reminders (default lead), Meet/Zoom link → Join button | Push notifications (watch channels) se sync |
| Gmail | `gmail.readonly` | Ticket/hotel emails → suggested reminders + checklist | ⚠️ Restricted scope — Google verification + security assessment lagta hai. Pehle v1 mein "forward to trips@…" alternative socho |
| Slack | OAuth v2 via backend: `chat:write`, `im:write`, `users.profile:write`, `commands` | DM nudges, auto status, running-late post, `/nudge`, saved message → reminder | Bot token backend pe |
| Outlook / Teams | Microsoft Graph `Calendars.Read` | Same as Google Calendar | v2 |
| Zoom | Event links parse kaafi | Join button | API v2 |
| WhatsApp | WhatsApp Business Platform (backend) | Nudges as messages | Opt-in + approved templates zaroori |
| Notion / Todoist | OAuth | Dated tasks → reminders | v2 |

Tokens sirf backend pe. App ko sirf `connected: true/false` + settings.

---

## 11. Empty, error, offline states
| Situation | UI |
|---|---|
| No reminders | Mascot sleep + "All quiet here. Tap the mic and just say it." |
| Mic permission denied | Toast + Create screen (typing) |
| STT ne kuch nahi suna | "I didn't catch that — try again?" + mic |
| Parse fail / server down | "Couldn't understand that right now." + "Type instead" |
| Offline | Banner "You're offline — alarms still work." |
| Integration token expired | Sync strip pe amber dot + "Reconnect Google Calendar" |

---

## 12. Analytics events (suggested)
`voice_started`, `voice_transcript_ready`, `parse_success{count, has_clarify}`, `clarify_answered`, `reminder_saved{source, category, count}`, `alert_shown`, `alert_action{ready|snooze|done, latency_s}`, `snooze_minutes`, `checklist_completed{type, items}`, `labs_nudge_feedback{up|down|not_leaving}`, `integration_connected{app}`, `integration_disconnected{app}`.

North-star: **% nudges acknowledged (ready/done) within 2 min**.

---

## 13. Accessibility
- Min tap target 44×44. Text scale 1.3x tak layout tootna nahi chahiye.
- Har icon button pe `Semantics(label: …)` (prototype mein aria-labels dekh lo).
- Color ke saath hamesha text/icon (category tag pe label likha hai).
- Alert TTS ke saath on-screen text same.
- Reduce motion → animations off.

---

## 14. Suggested build order
1. Theme + components + assets setup (tokens file, flutter_svg, fonts, launcher icon, splash).
2. Local DB + Reminder CRUD + Create screen + Home (Today/Reminders).
3. Local notifications + exact alarms + Alert screen (ready/snooze/done) + boot reschedule.
4. Voice: STT → backend parse (single + multi + clarify) → confirm → save → TTS.
5. Checklist + Arrival notification.
6. Integrations: Google Calendar → Slack → Gmail.
7. Onboarding + Permissions polish + analytics.
8. Labs (leaving detection) behind feature flag.

---

## 15. Open questions (product team se confirm karo)
1. Spoken alerts kabhi Hindi/Hinglish mein bhi chahiye? (abhi English only)
2. Account/login v1 mein chahiye ya local-only + integrations ke liye hi sign-in?
3. Default heads-up: 10 min (Settings) vs Hotel 15 min — final kya?
4. Gmail restricted scope ka effort lena hai v1 mein, ya email forwarding se start?
5. Assistant voice options (Aria etc.) — kaunsa TTS engine (device vs cloud)?
