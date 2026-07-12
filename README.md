# Velox

System-wide local dictation for macOS. Hold a key, talk, release — polished
text appears at your cursor in any app. 100% on-device, no subscription,
no cloud.

## Features

### Core dictation flow
- **Hold-to-talk anywhere**: global fn (Globe) hotkey via a CGEventTap;
  works in every app, browser field, and chat box
- **Alternate trigger**: Right ⌘ selectable in Settings (fn stays free)
- **Floating pill overlay**: Wisprflow-style capsule at bottom-center with a
  live waveform that follows your voice; shimmer animation while processing;
  never steals focus from the app you're typing in
- **Multi-monitor aware**: pill appears on the screen you're working on
- **Accidental-tap guard**: holds shorter than 0.25s are ignored
- **Held-press recovery**: press during warm-up or while a previous dictation
  is still processing → recording starts the instant the app is free

### Speech recognition (local)
- **NVIDIA Parakeet TDT v2** (English) running on the M2's Neural Engine via
  CoreML/FluidAudio — ~0.2s to transcribe a typical utterance, ~95%+ confidence
- **16kHz mono pipeline** from AVAudioEngine with proper AVAudioConverter
  resampling; audio never leaves the machine

### AI cleanup (local)
- **Apple Intelligence on-device model** strips filler words (um/uh/like),
  fixes punctuation, capitalization, and paragraphs — never adds content
- **Smart lists** (Wisprflow-style): enumerate with "one… two…" /
  "first… second…" / "make a list" and items come out as a numbered list;
  ordinary prose with numbers is never falsely converted
- **Backtrack**: self-corrections collapse — "coffee at 2 actually 3" →
  "coffee at 3"
- **Spoken punctuation**: "exclamation point", "period", "comma",
  "new paragraph" etc. produce the mark, not the words
- **App-aware tone** (Wisprflow's four categories): personal messaging
  (iMessage/Discord/WhatsApp) → casual; email, work messaging (Slack/Teams),
  and everything else → formal; VS Code/Terminal always literal
- **Manual tone setting**: Auto (default) / Formal / Casual / Very casual /
  Excited — forces one style everywhere except code editors
- **Custom vocabulary**: teach it exact spellings (Velox, CSCA48, MATA22,
  UTSC, Quercus, Piazza preloaded; editable in Settings) — phonetically close
  mishears get corrected
- **Never blocks a dictation**: hard 10s timeout and automatic fallback to the
  raw transcript on any model error; graceful passthrough when Apple
  Intelligence is off; toggleable in Settings

### Paste engine
- **Pastes at the cursor** of whatever app you were in (pasteboard swap + ⌘V)
- **Clipboard protection**: your real clipboard is restored ~0.4s after the
  paste — survives rapid back-to-back dictations, and never clobbers something
  you copied manually in between
- **Wrong-app guard**: if focus changed mid-dictation, the text lands on your
  clipboard instead of being typed into the wrong window

### Dashboard (main window)
- Sidebar app: **Home** (dictation stats — totals, words spoken, this week,
  typing time saved — plus recent dictations), **History**, **Dictionary**
  (tag-grid vocabulary editor), **Settings**
- Dock icon while the window is open; pure background agent when closed;
  Dock/Finder reopen brings the dashboard back

### Menu bar
- Bolt icon reflecting state (idle / recording waveform / processing / off)
- "Open Velox" (dashboard), dictation on/off toggle, "Warming up…" indicator,
  quick jumps to History and Settings
- **Settings**: trigger key, cleanup + tone controls, vocabulary editor, live
  permission status (mic / Input Monitoring / Accessibility / Apple
  Intelligence) with open-Settings shortcuts, fn-key setup reminder
- **History**: past dictations newest-first, raw vs cleaned view,
  per-row copy, clear-all; capped at 500, stored locally as JSON

### Reliability
- **Self-healing event tap**: health check every 3s revives the hotkey
  listener if macOS silently kills it
- **Self-healing permissions**: keeps retrying hotkey install until Input
  Monitoring is granted — no manual restart
- **Stable code-signing identity** ("Velox Dev" cert) so permission grants
  survive rebuilds

### Bonus: file transcription (CLI, v1)
- `swift run velox-dev transcribe <audio-file>` — transcribes any audio file
  at ~70x realtime (1-hour lecture ≈ 50s), any format, disk-backed for long
  files
- Full dev harness: `velox-dev hotkey|record|transcribe|cleanup|paste|overlay`
  tests each module standalone; `swift run velox-checks` runs 38 unit checks

## Build

No Xcode required — Swift CLT + SwiftPM only.

```
Scripts/make_dev_cert.sh   # one-time signing cert
Scripts/build_app.sh       # build → sign → install /Applications/Velox.app
```

First-run: grant Microphone, Input Monitoring, Accessibility; set
System Settings → Keyboard → "Press 🌐 key to" → Do Nothing; enable
Apple Intelligence for cleanup.

## Roadmap (v1.x)
- Command mode: select text, hold a second hotkey, speak an edit instruction
- WingmanOS transcribe-skill integration for lecture audio
- On-screen context reading (recipient names, conversation context) via
  Accessibility, behind a privacy toggle — Wisprflow's remaining edge
