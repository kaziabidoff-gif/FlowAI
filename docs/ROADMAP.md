# FlowAI — Development Roadmap

## 1. Objective

Build FlowAI as a native macOS application with two core capabilities:

1. Universal Voice Typing.
2. Direct AI Voice Chat.

Development will proceed incrementally, with each milestone verified before moving forward.

## 2. Development Principles

- Build one functional feature at a time.
- Prioritize a working application over premature complexity.
- Validate uncertain technical choices through practical testing.
- Test on the actual target Mac.
- Keep local processing and privacy as priorities.
- Follow approved decisions in `DECISIONS.md`.
- Do not implement future features prematurely.

## 3. Development Milestones

### M0 — Native Project Foundation

**Objective:** Establish the initial macOS application.

Tasks:
- [x] Create the native macOS Xcode project using Swift.
- [x] Configure the SwiftUI application entry point.
- [x] Establish the initial source-code and test structure.
- [x] Configure the project and Git repository.
- [x] Build and launch the application.

**Completion criteria:** The application builds and launches successfully on the target Mac.

### M1 — macOS Integration Foundation

**Objective:** Establish the essential macOS application interactions.

Tasks:
- [x] Implement menu bar integration.
- [x] Create the initial floating window.
- [x] Configure microphone permission handling.
- [ ] Prototype global keyboard shortcuts. (Implemented; awaiting manual verification.)
- [ ] Prototype clipboard-based text insertion. (Implemented; awaiting manual verification.)
- [ ] Investigate Accessibility permissions and application compatibility.

**Completion criteria:** Menu bar and window behavior work, microphone permission handling is verified, and shortcut and text-insertion approaches are validated.

### M2 — Audio and Speech Recognition

**Objective:** Establish reliable audio capture and local speech recognition.

Tasks:
- [ ] Implement microphone capture using AVFoundation. (Implemented; awaiting manual verification.)
- [ ] Handle audio session lifecycle and interruptions. (Implemented; awaiting manual verification.)
- [ ] Integrate whisper.cpp. (Implemented; awaiting verification with the microphone.)
- [ ] Evaluate suitable Whisper models.
- [ ] Evaluate Apple's Speech framework.
- [ ] Measure transcription accuracy, latency, memory, and CPU usage.

**Completion criteria:** FlowAI can capture microphone audio and produce usable local transcription, with a verified initial recognition approach.

### M3 — Universal Voice Typing MVP

**Objective:** Deliver the first major user-facing capability.

Tasks:
- [ ] Connect global shortcut to dictation. (Implemented; awaiting manual verification.)
- [ ] Integrate audio capture and transcription. (Implemented; awaiting manual verification.)
- [ ] Implement the Speak → Transcribe → Insert workflow. (Implemented; awaiting manual verification.)
- [ ] Insert text into the currently focused application. (Implemented; awaiting manual verification.)
- [ ] Handle recording cancellation and errors. (Implemented; awaiting manual verification.)
- [ ] Test across common macOS applications.

**Completion criteria:** Users can activate dictation, speak, and insert transcribed text into other applications without requiring a separate editing screen by default.

### M4 — Claude AI Integration

**Objective:** Establish reliable communication with Anthropic Claude.

Tasks:
- [ ] Integrate the Claude Messages API. (Implemented; awaiting a real API test.)
- [ ] Secure API credentials using macOS Keychain. (Implemented; awaiting a real API test.)
- [ ] Implement message submission. (Implemented; awaiting a real API test.)
- [ ] Implement streaming responses. (Implemented; awaiting a real API test.)
- [ ] Handle errors, cancellation, and network interruptions. (Implemented; awaiting a real API test.)
- [ ] Establish conversation state and persistence. (Implemented; awaiting a real API test.)

**Completion criteria:** FlowAI can securely communicate with Claude and display streamed responses.

### M5 — Direct AI Voice Conversation MVP

**Objective:** Connect speech recognition, Claude, and voice output.

Tasks:
- [ ] Connect microphone input to speech recognition. (Implemented; awaiting manual verification.)
- [ ] Send recognized text to Claude. (Implemented; awaiting manual verification.)
- [ ] Display streaming responses. (Implemented; awaiting manual verification.)
- [ ] Integrate AVSpeechSynthesizer. (Implemented; awaiting manual verification.)
- [ ] Implement playback controls. (Implemented; awaiting manual verification.)
- [ ] Support interruption and cancellation. (Implemented; awaiting manual verification.)
- [ ] Maintain conversation continuity. (Implemented; awaiting manual verification.)

**Completion criteria:** Users can speak to Claude, receive visible and audible responses, and interrupt playback to continue the conversation.

### M6 — Hybrid Recognition and Reliability

**Objective:** Improve recognition flexibility and application reliability.

Tasks:
- [ ] Evaluate cloud speech recognition providers.
- [ ] Implement optional cloud transcription where justified.
- [ ] Allow configuration of local and cloud recognition.
- [ ] Improve transcription error handling.
- [ ] Improve recovery from audio and network failures.
- [ ] Optimize responsiveness and resource consumption.
- [ ] Improve privacy and application settings.

**Completion criteria:** Local and optional cloud recognition work through a consistent interface, with clear user control and reliable error handling.

### M7 — Future Expansion

**Objective:** Explore capabilities beyond the initial release.

Potential features:
- Context-aware transcription.
- Improved text correction and formatting.
- Additional AI providers.
- Additional text-to-speech providers.
- More natural conversation and turn-taking.
- Multi-agent workflows.
- Parallel AI agent execution.
- Advanced application context integration.

These features are future possibilities, not requirements for the initial release.

## 4. Milestone Dependencies

M0 → M1 → M2 → M3 → M4 → M5 → M6 → M7

Some implementation and research tasks may overlap when useful, but milestone completion must follow the defined acceptance criteria.

## 5. Initial Release Scope

The initial usable release should include:

- Native macOS application.
- Menu bar and floating interface.
- Global keyboard shortcut.
- Microphone permission handling.
- Local speech recognition.
- Universal voice typing.
- Claude API integration.
- Streaming AI responses.
- Voice output.
- Interruptible AI voice conversation.
- Secure credential storage.

Cloud transcription is optional and should be included only after evaluating its benefits, cost, and privacy implications.

Multi-agent workflows, multiple AI providers, advanced context awareness, and cloud synchronization are not initial release requirements.

## 6. Progress and Completion

Track actual development progress in `PROGRESS_TRACKER.md`.

Use these statuses:

- Not Started
- In Progress
- Blocked
- Completed

A milestone is completed only when its acceptance criteria have been implemented and verified.

Detailed implementation tasks belong in the development workflow or issue tracker, not in this roadmap.

## 7. Current Status

**Current milestone:** M1 — macOS Integration Foundation

**Status:** In Progress (M0 completed on 2026-12-22)

**Immediate next action:** Manually verify dictation and voice chat end to end.

---

**Guiding principle:** Build a reliable voice typing experience first, then extend it into a complete AI voice conversation application.