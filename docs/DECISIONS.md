# FlowAI — Decisions

**Status:** Active  
**Last updated:** December 23, 2026

This document records the approved product direction, technology choices, and important constraints for FlowAI. Detailed implementation guidance belongs in `ARCHITECTURE.md`.

## 1. Product Decisions

| Decision | Status |
|---|---|
| Project name: FlowAI | Confirmed |
| Initial platform: macOS | Confirmed |
| Voice typing and direct AI voice chat | Confirmed |
| Default dictation: Speak → Transcribe → Insert | Confirmed |
| Initial AI provider: Anthropic Claude | Confirmed |
| Future multi-agent support | Planned, not initial scope |

**Core principle:** Voice typing should insert text directly into the currently focused application without requiring a separate editing screen.

## 2. Approved Technology Stack

| Component | Technology |
|---|---|
| Application | Native macOS |
| Primary language | Swift |
| UI | SwiftUI |
| Advanced macOS integration | AppKit |
| Audio capture and playback | AVFoundation |
| Initial local speech recognition | whisper.cpp |
| AI communication | Anthropic Claude Messages API |
| Initial text-to-speech | AVSpeechSynthesizer |
| Local persistence | SwiftData |
| Credential storage | macOS Keychain |
| Networking | URLSession + Swift Concurrency |
| Development | Claude Code, Xcode, Swift Package Manager |
| Language mode | Swift 6 |
| Unit testing | Swift Testing |
| Minimum macOS version | 15.0 (provisional) |
| App Sandbox | Disabled; Hardened Runtime enabled |
| Global keyboard shortcut | Carbon `RegisterEventHotKey`; default ⌃⇧Space |

The App Sandbox is disabled because the Accessibility API, expected to be needed for text insertion, does not work from a sandboxed app. This rules out Mac App Store distribution.

The global shortcut uses Carbon because it needs no Accessibility or Input Monitoring permission, consumes the keystroke, reports press and release, and adds no dependency. The shortcut is read from `UserDefaults`; there is no recorder yet. A saved shortcut must include Command or Control, because macOS 15.0 and 15.1 reject Option/Shift-only shortcuts. Carbon cannot use a modifier key on its own, such as Fn.

Text is inserted by writing it to the clipboard and sending ⌘V, which needs Accessibility access. The previous clipboard is then restored unless something else was copied meanwhile. Without access, or during secure input, the text is only copied. Audio is captured with `AVAudioEngine` as 16 kHz mono and kept in memory only, up to five minutes.

whisper.cpp v1.9.1 (the newest release with a prebuilt Apple framework when added) comes in through the local package `Packages/Whisper`, pinned by checksum. The initial model is the multilingual `base`, expected at `~/Library/Application Support/FlowAI/Models/ggml-base.bin`; it is not in the repository, and in-app download is not built yet. The model must be unloaded before the app exits, or ggml crashes.

⌃⇧Space starts and stops dictation (it no longer toggles the panel, which stays available from the menu). The app that was frontmost when recording started receives the text; if it cannot be brought back, the text is only copied.

Claude is called over HTTPS with `URLSession` (there is no official Swift SDK), using model `claude-opus-5-6` at medium effort, streaming, with server-side refusal fallback. A refused or cut-off reply is discarded; a reply you stop is kept. The API key is stored only in the Keychain. One conversation is saved with SwiftData in `~/Library/Application Support/FlowAI/Conversations.store`, and is sent with each request.

Voice chat is turn-based: nothing listens until the microphone button is pressed, and speech is stopped before it opens. Replies to spoken messages are read aloud sentence by sentence with `AVSpeechSynthesizer`; replies to typed messages are not. Dictation and voice chat share one recogniser and never use the microphone at the same time.

Universal dictation never opens a FlowAI window; a small draggable panel that cannot take focus shows status and transcript, and its position is kept in `UserDefaults`. Text follows the cursor: keyboard focus is read through the Accessibility API immediately before each paste. It is held while focus is on FlowAI, a secure field or a clearly non-text control. Apps that report only a window, group or web area are pasted into and checked by whether the text is read. The clipboard is restored only after the text has been read from it; if nothing reads it, the text stays there.

Live dictation cuts audio at pauses (or at the quietest point after 5 s), transcribes each stretch once and pastes it once; nothing already pasted is revised. Fixed 1.5 s windows were rejected after they broke words in tests. It never takes focus. If transcription fails, the rest is transcribed when recording stops. `liveDictation = false` in `UserDefaults` restores insert-at-the-end.

The dictation window is a fixed-size dark pill that expands upward; transcript scrolls inside it rather than resizing it. Pausing closes the microphone and resuming continues the same session; the five-minute limit counts recorded time.

Voice shortcuts are user-written `code = text` lines in a plain text file in Application Support, read when dictation starts. Expansion applies to finalized dictation text only, not previews or AI chat. The file is unencrypted and not meant for passwords.

C and C++ may be used for established libraries such as whisper.cpp.

## 3. Architecture and Development Principles

1. **Native first:** Prefer macOS-native APIs and capabilities.
2. **Modular:** Keep audio, speech recognition, AI, TTS, text insertion, and UI responsibilities separate.
3. **Provider-independent:** Design interfaces so future AI, STT, and TTS providers can be added without rewriting unrelated components.
4. **Local processing priority:** Prefer local processing where practical.
5. **Privacy:** Do not retain raw microphone recordings by default. Store credentials securely in Keychain.
6. **Performance:** Measure latency, memory, CPU/GPU usage, battery impact, and thermal behavior on target hardware.
7. **Incremental development:** Build and verify one functional feature at a time.
8. **Simplicity:** Avoid unnecessary dependencies, abstractions, and premature optimization.

## 4. Open Decisions

These choices require research or practical testing before finalization:

- Final minimum supported macOS version (15.0 for now).
- Best Whisper model and configuration.
- Whether Apple's Speech framework should supplement Whisper.
- Cloud speech recognition provider.
- Reliable text insertion across macOS applications.
- Future cloud TTS provider.
- Final floating-window and menu bar interaction design.

Do not treat open decisions as approved implementation requirements.

## 5. Superseded Technology Choices

The earlier proposed Tauri architecture has been replaced by the native Swift direction.

| Previous choice | Current direction |
|---|---|
| Tauri | Native macOS |
| React | SwiftUI |
| TypeScript | Swift |
| Vite | Xcode build system |
| Rust application backend | Swift |
| Direct SQLite management | SwiftData initially |

These technologies are not inherently unsuitable; they were replaced to better suit FlowAI's macOS-only initial target.

---

**Decision rule:** Research and discuss meaningful architectural changes before replacing an approved technology. Update this document whenever a major decision changes.