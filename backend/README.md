# Nudgilo backend

The Flutter project already has reminder, voice, and alarm screens. Its current reminder list is seeded from sample data, the voice sheet simulates parsing, and the alarm screen is a preview. This Node.js service persists one-off reminders and prepares the schedule and audio for the mobile app.

## Run locally

Use Node.js 24 or newer. SQLite is built into Node.js, so there are no npm dependencies to install.

```sh
cd backend
cp .env.example .env
npm start
```

Set `OPENAI_API_KEY` in `.env` to enable transcription, AI parsing, and MP3 synthesis. Manual scheduling works without the key. The server defaults to `127.0.0.1:3000` and saves reminders and generated audio to `data/reminders.sqlite`. For testing from a phone, set `HOST=0.0.0.0` and a private `NUDGILO_API_TOKEN`, then use the development machine's LAN address. Send `Authorization: Bearer <token>` on API calls other than health. The token grants access to this single user's reminder database. Use HTTPS and per-user authentication before exposing a multi-user service.

## API

All routes use the `/api/v1` prefix.

| Method and route | Purpose |
| --- | --- |
| `GET /health` | Server health |
| `POST /reminders` | Save one reminder or an array of up to ten reminders atomically |
| `GET /reminders` | List all saved reminders |
| `GET /reminders/due` | List active reminders whose alert time has arrived |
| `GET /reminders/:id` | Retrieve one reminder |
| `PATCH /reminders/:id` | Set `status` to `acknowledged`, `done`, `missed`, or `snoozed`. For snooze, include `snoozeMinutes` |
| `DELETE /reminders/:id` | Delete a reminder and its cached audio |
| `POST /voice/transcribe` | Upload up to 10 MiB of raw M4A, MP3, WAV, WebM, or Ogg audio with its audio Content-Type. Returns `transcript` |
| `POST /voice/parse` | Send JSON with `command` and `timeZone`. Returns reminder drafts or a clarification |
| `GET /reminders/:id/audio` | Generate and cache an MP3 for a saved voice reminder, or retrieve the cached MP3 |

### Create a spoken reminder

```sh
curl http://127.0.0.1:3000/api/v1/reminders \
  -H 'Content-Type: application/json' \
  -d '{"title":"Call Mom","timeZone":"Asia/Kolkata","localDateTime":"2030-05-10T18:30"}'
```

Use the user's IANA time zone and a future local date and time with minute precision. The response contains `eventAt` and `nudgeAt` in UTC. The lead time defaults to zero, so the alert is due at the selected time. You can send `leadMinutes` for an early alert or `alertStyle: "notification"` for a notification without generated audio.

### Connect Flutter

1. Send a recorded command to transcription or send typed text directly to parsing. Display any clarification and let the user review the draft before saving it. To save multiple drafts, send the returned `timeZone` and `reminders` with `source: "voice"` to `POST /reminders`.
2. Schedule an operating-system alert using the returned `nudgeAt`. For a voice reminder, fetch and cache the MP3 ahead of time. The response also contains `spokenText` for on-device speech where supported. Disclose to the user when the voice is AI-generated.
3. Reschedule the local alert after snoozing and cancel it after completion or deletion. The due route returns reminders repeatedly until their status or due time changes, so clients that poll should deduplicate by ID and alert time.

The API does not send push notifications or execute code on the phone at the scheduled time. Speaking while the phone is locked or the app is closed requires native mobile scheduling and playback integration and testing on each target platform.

Run `npm test` from this directory to exercise SQLite, scheduling, and the HTTP API with mocked AI responses.
