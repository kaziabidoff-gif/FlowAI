# FlowAI — Progress Tracker

## 1. Project Status

- **Overall status:** In Progress
- **Current milestone:** M1 — macOS Integration Foundation
- **Current milestone status:** In Progress
- **Last updated:** 2026-12-23

## 2. Milestone Progress

| Milestone | Description | Status |
|---|---|---|
| M0 | Native Project Foundation | Completed |
| M1 | macOS Integration Foundation | In Progress |
| M2 | Audio and Speech Recognition | In Progress |
| M3 | Universal Voice Typing MVP | In Progress |
| M4 | Claude AI Integration | In Progress |
| M5 | Direct AI Voice Conversation MVP | In Progress |
| M6 | Hybrid Recognition and Reliability | Not Started |
| M7 | Future Expansion | Not Started |

## 3. Current Work

**M1 — macOS Integration Foundation**

- [x] Menu bar integration and floating window (Task 1).
- [x] Microphone permission handling (Task 2).
- [ ] Global keyboard shortcut prototype (Task 3) — implemented, awaiting manual verification.
- [ ] Clipboard-based text insertion prototype — implemented, awaiting manual verification.
- [ ] Accessibility permissions and application compatibility — permission handling implemented; app compatibility not yet tested.

**M2 — Audio and Speech Recognition** (started while M1 manual checks are pending)

- [ ] Microphone capture with AVFoundation — implemented, awaiting manual verification.
- [ ] Audio lifecycle and interruptions — implemented, awaiting manual verification.
- [ ] whisper.cpp integration — implemented; verified on synthetic speech, not yet on the microphone.

M0 verification (2026-12-22): Debug and Release builds succeeded, 1 unit test passed, and the Release app launched and opened a window on the target Mac.

Task 1 verification (2026-12-22): Debug and Release builds succeeded, 6 unit tests passed, and manual testing on the target Mac was confirmed by the user.

Task 2 verification (2026-12-23):

- Microphone permission is requested only after the user explicitly clicks Allow Microphone; no prompt appears automatically at launch.
- The app handles the authorized, not determined, denied, and restricted states, using Apple's microphone authorization APIs.
- Permission state is shared between the floating panel and menu bar, and refreshes when the panel or menu opens and when the app becomes active.
- Permission persists after restarting FlowAI with Apple Development signing.
- Debug and Release builds succeeded, and all 15 automated tests passed.
- Note: manual denial handling was not separately verified; automated tests cover the denied state.

Task 3 automated checks (2026-12-23):

- Global shortcut ⌃⇧Space toggles the floating panel, using Carbon `RegisterEventHotKey` (M3 later changed it to dictation).
- Debug and Release builds succeeded, and all 22 automated tests passed.
- The Release app reported successful registration at launch.
- Not yet verified: pressing the shortcut from other applications.

Text insertion and audio capture automated checks (2026-12-23): Debug and Release builds succeeded, and all 32 automated tests passed. No real keystrokes were sent and no real audio was recorded by the tests.

whisper.cpp checks (2026-12-23): Debug and Release builds succeeded and all 37 automated tests passed. A separate harness using the app's converter and recogniser transcribed a 3.9 s `say` recording correctly on the M1 (8 GB) with the multilingual `base` model: about 0.3–0.6 s when warm, 0.9 s on a fresh launch, 19 s on the very first run (one-time Metal shader compile), about 295 MB peak memory.

**M3 — Universal Voice Typing MVP**

- [ ] Shortcut → record → transcribe → insert, with cancellation and error handling — implemented, awaiting manual verification.
- [ ] Test across common macOS applications.

Dictation automated checks (2026-12-23): Debug and Release builds succeeded and all 42 tests passed, using fake microphone, recogniser, clipboard and focus.

**M4 — Claude AI Integration**

- [ ] Messages API, Keychain, streaming, errors and cancellation, saved conversation, chat window — implemented; not yet tried against the real API.

Claude integration automated checks (2026-12-23): Debug and Release builds succeeded and all 51 tests passed, with canned network responses, an in-memory key store and an in-memory conversation store.

**M5 — Direct AI Voice Conversation MVP**

- [ ] Turn-based voice chat: speak, transcribe, send, stream, read aloud, interrupt and stop — implemented; not yet tried with a real microphone, API key or speech output.

Voice chat automated checks (2026-12-23): Debug and Release builds succeeded and all 58 tests passed, with fake microphone, recogniser, speech output and Claude client.

Dictation reliability fix (2026-12-23): the first real attempt only copied the text, because Accessibility access had not yet been granted. Fixed permission re-checking, added focus and secure-field checks and a small non-focusing indicator, and made clipboard restore wait until the text is read. Debug and Release builds succeeded and all 61 tests passed; a two-process check confirmed the read detection. Not yet re-verified in real applications.

Live dictation (2026-12-23): text is inserted during recording at pauses, or after 5 s of unbroken speech, with a preview in the indicator. Debug and Release builds succeeded and all 68 tests passed. On generated English speech the result matched whole-recording transcription; a generated Spanish sample was transcribed poorly either way. Not yet verified with a real microphone or in real applications.

Cursor following and draggable indicator (2026-12-23): text now goes wherever the cursor is at paste time, is held when there is no place to type, and is copied if none exists when dictation stops. The indicator can be dragged, shows the transcript, grows with it and remembers its position. Debug and Release builds succeeded and all 73 tests passed, including one driving the real window. Not yet verified in any real application or on multiple displays.

Dictation pill redesign (2026-12-23): dark glass pill with compact and expanded layouts, waveform from recorded input, scrolling transcript, pause/resume, and a settings menu. Debug and Release builds succeeded and all 76 tests passed; layouts were checked from rendered images. Not yet verified by hand: blur, clicking, dragging, animation and multiple displays.

Waveform fix and voice shortcuts (2026-12-23): the waveform now redraws from live levels. Spoken codes such as "code 4" are replaced in universal dictation by text the user writes in a shortcuts file. Debug and Release builds succeeded and all 82 tests passed. Voice shortcuts are not yet verified with a real voice.

## 4. Blockers

None currently identified.

## 5. Next Action

Manually verify dictation and voice chat end to end; fix what that finds before starting M6.

## 6. Tracker Maintenance Rules

- Update this file whenever meaningful development progress occurs.
- Mark tasks completed only after their implementation has been verified.
- Update the current milestone and next action whenever work moves forward.
- Record blockers when they arise and remove them when resolved.
- Keep milestone statuses consistent with actual progress.
- Do not duplicate roadmap details or turn this file into a development diary.
- Do not mark planned or partially implemented functionality as completed.

### Status Definitions

- **Not Started:** Work has not begun.
- **In Progress:** Work is actively being implemented.
- **Blocked:** Work cannot proceed due to an unresolved issue.
- **Completed:** All milestone completion criteria have been met and verified.

**Source of truth:** `ROADMAP.md` defines what we intend to build. This tracker records what has actually been completed.