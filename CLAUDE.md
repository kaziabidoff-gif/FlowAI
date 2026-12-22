# FlowAI — Claude Code Instructions

## 1. Project Overview

FlowAI is a native macOS application with two core capabilities:

- **Universal Voice Typing:** Speak, transcribe, and insert text into the currently focused application.
- **Direct AI Voice Chat:** Speak to an AI assistant, receive responses, and hear them spoken aloud.

The initial AI provider is Anthropic Claude. Prioritize local processing, privacy, responsiveness, and simplicity.

## 2. Documentation — Read Only What's Relevant

Do not automatically read every project document at the beginning of a task.

First, understand the user's request. Then identify and read only the documentation needed to complete that task.

Available documentation:

| Document | Read when working on |
|---|---|
| `docs/PROJECT_OVERVIEW.md` | Product requirements, user experience, or feature scope |
| `docs/DECISIONS.md` | Technology choices, dependencies, or architectural decisions |
| `docs/ARCHITECTURE.md` | Application structure, components, services, or data flow |
| `docs/ROADMAP.md` | Milestones, priorities, or development planning |
| `docs/DEVELOPMENT_WORKFLOW.md` | Development process, testing, Git, or code review |

Read multiple documents only when the task genuinely requires them.

For implementation tasks, normally start with `ARCHITECTURE.md` and `DECISIONS.md`, then consult the relevant feature requirements. Inspect the actual source code before making changes.

If an important requirement or decision is unclear, consult the relevant documentation rather than making assumptions.

If documentation conflicts with the implementation or another approved decision, investigate and explain the discrepancy before making significant changes.

## 3. Technical Direction

Follow the approved technology choices in `docs/DECISIONS.md`.

The project is a native macOS application built primarily with Swift and SwiftUI, using AppKit when needed.

Do not introduce a different application framework, replace approved technologies, or make significant architectural changes without discussing them first.

## 4. Development Rules

- Understand existing code before modifying it.
- Plan substantial changes before implementation.
- Work on one logical feature or task at a time.
- Follow the approved architecture and existing project conventions.
- Keep implementations simple, modular, and maintainable.
- Avoid unnecessary dependencies and abstractions.
- Preserve existing functionality unless a change is explicitly requested.
- Handle errors, cancellation, and resource cleanup.
- Never hardcode credentials or expose sensitive information.
- Do not perform destructive operations without explicit approval.

Follow `docs/DEVELOPMENT_WORKFLOW.md` for the detailed development and verification process.

## 5. Verification and Reporting

After making changes:

- Review the modified files and Git diff.
- Build the application when applicable.
- Run relevant tests.
- Report what changed and which checks actually passed.
- Clearly identify untested behavior, known limitations, and remaining work.

Do not claim that something works merely because the code was written or the project compiled.

For macOS-specific functionality, distinguish automated test results from actual application testing.

## 6. Keep Context and Documentation Efficient

- Do not load unrelated documentation or source files.
- Do not repeat entire documentation files in responses.
- Do not invent project structure, commands, dependencies, or platform requirements.
- Inspect the actual repository when information is missing.
- Update relevant documentation when approved decisions or implementation details change.
- Keep this file concise. Add only instructions that are useful across most development sessions.

**Primary principle:** Understand the task first, load only the context it needs, follow approved decisions, and verify every implementation.