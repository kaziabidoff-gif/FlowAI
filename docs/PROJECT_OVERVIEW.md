# FlowAI — Project Overview

## 1. Introduction

**FlowAI** is a personal, voice-first AI application for macOS designed to make communication with computers and AI assistants faster, easier, and more natural.

The application has two primary capabilities:

1. **Universal Voice Typing** — Speak naturally and insert transcribed text into whichever application is currently active.
2. **Direct AI Voice Conversation** — Talk directly with an AI assistant and receive spoken responses.

FlowAI aims to reduce the gap between human intention and AI execution. Users should be able to express their thoughts naturally without constantly worrying about typing, formatting, or constructing perfectly structured prompts.

## 2. Product Vision

The long-term vision is to create a natural communication layer between people and their computers.

FlowAI should eventually support:

- Natural, continuous interaction with AI.
- Faster communication without unnecessary typing.
- Context-aware speech recognition.
- Minimal interruptions between thinking and communicating.
- Multiple AI providers and assistants.
- Interruptible conversations and natural turn-taking.
- Potential integration with multiple AI agents and parallel workflows.

These are long-term goals. Initial development will focus on delivering a reliable macOS application with two useful voice-based capabilities.

## 3. Core Features

### 3.1 Universal Voice Typing

Universal Voice Typing allows users to dictate text into almost any macOS application.

The intended workflow:

1. Activate FlowAI using a global keyboard shortcut.
2. Speak naturally.
3. FlowAI captures and transcribes the speech.
4. The transcription is cleaned up and formatted where appropriate.
5. The resulting text is inserted into the currently focused application.

Target applications include:

- Claude and Claude Code
- VS Code
- Terminal
- Web browsers
- Email applications
- Other macOS applications

**User experience requirements:**

- Work across applications, not just inside FlowAI.
- Support global keyboard shortcuts.
- Recognize natural speech, including incomplete sentences and conversational phrasing.
- Produce readable, appropriately formatted text.
- Prioritize speed and minimal interaction.

**Default behavior: Speak → Transcribe → Insert.**

A separate editing interface must not be required during normal use. Optional review, correction, or editing capabilities may be provided when needed, without slowing down the default workflow.

The initial text insertion approach may use the macOS clipboard and simulated paste actions.

### 3.2 Direct AI Voice Conversation

Users should be able to communicate with an AI assistant through natural speech instead of typing messages.

The initial AI provider will be Anthropic Claude.

The intended interaction:

1. The user activates voice conversation.
2. FlowAI captures microphone input.
3. Speech is converted into text.
4. The text is sent to Claude.
5. Claude generates a streaming response.
6. The response appears in the interface.
7. Text-to-speech converts the response into audio.
8. The user listens and can interrupt the response when necessary.

**User experience requirements:**

- Natural voice input.
- Visible conversation history.
- Streaming AI responses.
- Spoken AI responses.
- Ability to interrupt ongoing speech.
- Ability to continue the conversation naturally.
- Minimal delay between user input and AI response.

FlowAI will initially orchestrate speech recognition, AI responses, and text-to-speech rather than depending on a native full-duplex audio conversation API.

## 4. Speech Recognition Requirements

FlowAI will use a hybrid speech recognition approach combining local and cloud-based processing.

The intended priorities are:

- Prefer local transcription when practical.
- Support cloud transcription as an optional alternative or fallback.
- Allow users to configure transcription preferences.
- Minimize unnecessary transmission of audio to external services.
- Avoid retaining raw audio recordings by default.
- Consider performance optimization for Apple Silicon Macs.

Speech recognition should prioritize accuracy, speed, and natural language understanding.

## 5. User Experience Principles

FlowAI should feel like a lightweight tool that is always available when needed.

Its design and behavior should follow these principles:

1. **Speed first:** Minimize the time between speaking and completing an action.
2. **Minimal interaction:** Avoid unnecessary windows, confirmations, and editing steps.
3. **Natural communication:** Allow users to speak conversationally rather than using rigid commands.
4. **Low interruption:** Keep the user focused on their current work.
5. **Reliability:** Voice capture, transcription, and insertion should behave predictably.
6. **User control:** Provide control over recording, transcription, playback, and privacy.
7. **Progressive complexity:** Introduce advanced functionality only when it provides meaningful value.

## 6. macOS Integration

FlowAI is initially designed exclusively for macOS.

The application should progressively support:

- System-wide keyboard shortcuts.
- Microphone access and permissions.
- Menu bar integration.
- A lightweight floating interface.
- Clipboard access.
- System-wide text insertion.
- Accessibility permissions where necessary.
- Secure storage of API credentials.

These capabilities should be implemented carefully, respecting macOS security and permission requirements.

## 7. Initial Product Scope

The first development phase should focus on making both core features usable.

**Universal Voice Typing**
- Activate through a global shortcut.
- Capture microphone audio.
- Transcribe speech.
- Clean up and format the text.
- Insert text into the currently focused application.

**Direct AI Voice Conversation**
- Capture voice input.
- Transcribe speech.
- Communicate with Claude.
- Display streaming responses.
- Convert responses into speech.
- Support interruption and continued conversation.

**Supporting functionality**
- Minimal desktop interface.
- Recording and playback controls.
- Basic settings.
- Secure API credential storage.
- Conversation history.

Advanced multi-agent workflows, multiple AI providers, and sophisticated context-aware automation are outside the initial implementation scope.

## 8. Success Criteria

The initial usable version of FlowAI should demonstrate the following:

- It launches reliably as a macOS desktop application.
- Users can activate voice typing from another application.
- Spoken words are transcribed and inserted into the focused application.
- Users can communicate with Claude through voice.
- Claude responses are displayed and spoken aloud.
- Users can interrupt AI speech.
- The application remains responsive during recording, transcription, and conversations.
- API credentials and user audio are handled with appropriate privacy protections.

The priority is to deliver two reliable, practical workflows rather than many partially implemented features.

## 9. Current Project Status

**Project name:** FlowAI  
**Platform:** macOS  
**Project type:** Personal AI-powered voice interface  
**Development status:** Planning / Initial implementation not started

Product direction and the initial technology choices have been established.

The application has not yet been scaffolded. Audio capture, speech recognition, universal text insertion, Claude integration, and text-to-speech remain unimplemented.

The next stage is to establish the desktop application foundation and begin implementing the core functionality incrementally.

---

*This document defines FlowAI's product vision, requirements, and initial scope. Technical architecture, implementation decisions, and development progress are maintained in separate project documents.*