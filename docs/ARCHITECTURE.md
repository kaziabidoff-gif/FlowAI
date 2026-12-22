# FlowAI — Application Architecture

**Status:** Initial architecture  
**Platform:** macOS  
**Primary language:** Swift  
**Last updated:** December 22, 2026

## 1. Architecture Overview

FlowAI is a native macOS application built with Swift.

The application follows a modular architecture with three main layers:

1. **Presentation:** Windows, views, user interactions and application state.
2. **Application:** Dictation and voice-chat workflows.
3. **Services:** Audio, speech recognition, AI communication, text-to-speech, text insertion and persistence.

The goal is to keep individual responsibilities separate while allowing features to share common services.

## 2. Main Components

### A. Presentation Layer

**Technologies:** SwiftUI and AppKit

Responsible for:
- Main and floating windows.
- Menu bar interface.
- Recording and processing indicators.
- Dictation and voice-chat interfaces.
- Conversation history and settings.

SwiftUI should be the primary UI framework. Use AppKit when a feature requires capabilities or control that SwiftUI does not conveniently provide.

Views display application state and communicate with their respective feature controllers. They should not directly handle API requests or audio processing.

### B. Feature Controllers

Each primary feature has its own controller responsible for coordinating its workflow.

**Dictation Controller**
- Starts and stops dictation sessions.
- Coordinates audio capture and transcription.
- Sends the resulting text for insertion.
- Handles cancellation and errors.

**Voice Chat Controller**
- Manages conversation state.
- Coordinates speech recognition and Claude requests.
- Handles streamed responses.
- Controls speech playback and interruption.

These controllers share common services but maintain independent workflow states.

### C. Audio Service

**Technology:** AVFoundation

Responsible for:
- Microphone capture.
- Audio buffer management.
- Audio playback support.
- Audio resource lifecycle.

Audio capture should be independent of the selected speech recognition engine.

Use AVAudioEngine where its real-time audio processing capabilities are required.

### D. Speech Recognition Service

Responsible for converting audio into text.

Initial implementation:
- Local transcription using whisper.cpp.
- A common interface for speech recognition.
- Future evaluation of Apple's Speech framework.
- Optional cloud recognition integration.

Provider-specific implementation must remain separate from the dictation and voice-chat workflows.

The selected recognition engine should be replaceable without rewriting those workflows.

### E. AI Service

**Initial provider:** Anthropic Claude Messages API

Responsible for:
- Sending user messages.
- Managing API communication.
- Streaming response text.
- Handling conversation context.
- Supporting cancellation and API errors.

Use URLSession and Swift concurrency for networking.

Claude-specific API logic should remain isolated from the voice-chat controller.

### F. Text-to-Speech Service

**Initial implementation:** AVSpeechSynthesizer

Responsible for:
- Converting response text into speech.
- Starting and stopping playback.
- Handling interruption and completion.

The service should have a clear interface so another TTS provider can be integrated later.

### G. Text Insertion Service

Responsible for inserting transcribed text into the currently focused macOS application.

Initial approach:
- Use NSPasteboard for clipboard-based insertion.
- Evaluate automated paste or other native insertion mechanisms.
- Handle Accessibility permissions where required.

Clipboard insertion must be tested across different applications. Do not assume every application behaves identically.

### H. Data and Security

**Technologies:** SwiftData, UserDefaults and macOS Keychain.

Responsibilities:
- Persist conversation history using SwiftData.
- Store simple preferences using UserDefaults.
- Store API credentials securely in Keychain.

Raw microphone recordings must not be retained by default.

## 3. How the Components Work Together

### Workflow A — Universal Voice Typing

```text
Global Shortcut
      ↓
Dictation Controller
      ↓
Audio Service
      ↓
Speech Recognition Service
      ↓
Transcribed Text
      ↓
Text Insertion Service
      ↓
Currently Focused macOS Application
```

Expected behavior:

1. The user activates FlowAI using a global shortcut.
2. FlowAI captures microphone audio.
3. The speech recognition service converts it into text.
4. The resulting text is inserted into the focused application.
5. The session ends and FlowAI returns to its idle state.

The default workflow must not require a separate editing screen.

### Workflow B — Direct AI Voice Conversation

```text
User Speaks
     ↓
Audio Service
     ↓
Speech Recognition
     ↓
Recognized Text
     ↓
Voice Chat Controller
     ↓
Claude API
     ↓
Streamed Response
     ↓
Text-to-Speech
     ↓
Audio Playback
     ↓
Next Conversation Turn
```

Expected behavior:

1. The user starts a voice conversation.
2. FlowAI captures and transcribes speech.
3. The recognized text is sent to Claude.
4. Claude's response is streamed into the application.
5. The response is displayed and passed to TTS.
6. FlowAI plays the generated speech.
7. The user can continue speaking or interrupt playback.

The architecture should support cancellation of an active request and speech playback.

## 4. Communication and Engineering Rules

- Views communicate with their feature controllers rather than directly accessing infrastructure services.
- Feature controllers coordinate workflows but do not implement individual providers.
- Dictation and voice chat reuse shared audio and speech recognition services.
- Provider-specific code stays inside its respective service.
- Long-running audio, transcription and networking operations must not block the main UI thread.
- Use Swift concurrency and cancellation where appropriate.
- Keep UI state separate from persistent data.
- Introduce abstractions where they provide a real benefit; avoid unnecessary layers for hypothetical future features.

## 5. Suggested Project Organization

The following is a proposed logical structure. Create directories as their corresponding features are implemented.

```text
FlowAI/
├── App/
│   ├── FlowAIApp.swift
│   └── AppState.swift
│
├── Features/
│   ├── Dictation/
│   ├── VoiceChat/
│   └── Settings/
│
├── Services/
│   ├── Audio/
│   ├── SpeechRecognition/
│   ├── AI/
│   ├── TextToSpeech/
│   └── TextInsertion/
│
├── Platform/
│   ├── Hotkeys/
│   ├── Permissions/
│   └── MenuBar/
│
├── Data/
│   ├── Models/
│   └── Persistence/
│
├── Shared/
│
└── Tests/
```

The actual Xcode project and source-file organization may be adjusted during scaffolding. Do not create empty folders or unnecessary modules just to match this diagram.

## 6. Reliability, Privacy and Testing

The application must handle:
- Microphone permission denial.
- Audio capture failures.
- Transcription errors.
- Network and Claude API failures.
- Missing or invalid credentials.
- Text insertion failures.
- Interrupted and cancelled operations.

Testing should cover:

| Area | Main verification |
|---|---|
| Audio | Capture, playback and resource cleanup |
| Speech recognition | Accuracy, latency and language support |
| AI | API communication, streaming and cancellation |
| TTS | Speech output and interruption |
| Dictation | Text insertion across applications |
| Hotkeys | Reliable system-wide activation |
| Storage | Correct persistence |
| Security | Keychain access and credential handling |

Performance should be measured on the actual target Mac, including memory consumption, CPU/GPU usage, transcription latency and thermal impact.

## 7. Open Implementation Details

These decisions must be validated during implementation rather than assumed:

- Minimum supported macOS version.
- Exact Whisper model and configuration.
- Apple Speech framework versus whisper.cpp performance and language coverage.
- Cloud speech recognition provider.
- Global shortcut implementation.
- Reliable system-wide text insertion mechanism.
- Final audio processing configuration.

Record meaningful changes to approved architecture in `DECISIONS.md`.

---

**Architecture principle:** Keep FlowAI native, modular and simple. Build one working feature at a time, reuse services where appropriate, and introduce complexity only when a demonstrated requirement justifies it.