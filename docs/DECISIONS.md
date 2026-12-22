# FlowAI — Decisions

**Status:** Active  
**Last updated:** December 22, 2026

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

The App Sandbox is disabled because the Accessibility API, expected to be needed for text insertion, does not work from a sandboxed app. This rules out Mac App Store distribution.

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
- Global keyboard shortcut implementation.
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