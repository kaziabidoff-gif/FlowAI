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
| M2 | Audio and Speech Recognition | Not Started |
| M3 | Universal Voice Typing MVP | Not Started |
| M4 | Claude AI Integration | Not Started |
| M5 | Direct AI Voice Conversation MVP | Not Started |
| M6 | Hybrid Recognition and Reliability | Not Started |
| M7 | Future Expansion | Not Started |

## 3. Current Work

**M1 — macOS Integration Foundation**

- [x] Menu bar integration and floating window (Task 1).
- [x] Microphone permission handling (Task 2).
- [ ] Global keyboard shortcut prototype.
- [ ] Clipboard-based text insertion prototype.
- [ ] Accessibility permissions and application compatibility.

M0 verification (2026-12-22): Debug and Release builds succeeded, 1 unit test passed, and the Release app launched and opened a window on the target Mac.

Task 1 verification (2026-12-22): Debug and Release builds succeeded, 6 unit tests passed, and manual testing on the target Mac was confirmed by the user.

Task 2 verification (2026-12-23):

- Microphone permission is requested only after the user explicitly clicks Allow Microphone; no prompt appears automatically at launch.
- The app handles the authorized, not determined, denied, and restricted states, using Apple's microphone authorization APIs.
- Permission state is shared between the floating panel and menu bar, and refreshes when the panel or menu opens and when the app becomes active.
- Permission persists after restarting FlowAI with Apple Development signing.
- Debug and Release builds succeeded, and all 15 automated tests passed.
- Note: manual denial handling was not separately verified; automated tests cover the denied state.

## 4. Blockers

None currently identified.

## 5. Next Action

Research and plan the next M1 task, the global keyboard shortcut prototype, and get approval before implementing.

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