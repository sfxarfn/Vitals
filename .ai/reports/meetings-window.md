# meetings-window — Calendar history and notes in their own window

**Status:** Done — 2026-12-22
**Why:** Sofyan asked for a meetings dashboard: a calendar with meeting history and the notes of recorded meetings, modern and not stiff. Built to the second mockup.

## What changed
- `Vitals/Meetings/` (new) — `MeetingStore` (calls, notes and transcripts on disk), `MeetingCalendar` (EventKit, joined with calls), `MeetingsWindow`, `MeetingsView`.
- `Vitals/Notch/NotchController.swift` — files each call as it ends; **Meetings** in the right-click menu.
- `Vitals/Interactions/MeetingPage.swift` — with no call, the page opens the window.
- `Vitals/VitalsApp.swift` — closing Settings no longer takes the Dock icon while Meetings is open.
- `Vitals.xcodeproj/project.pbxproj` — calendar resource access and its usage text, Debug and Release.
- `README.md` and the steering docs — the window, its permission, and what it stores.

## Verification
- Release build succeeds. Not run yet: light and dark, keyboard use, the calendar prompt and matching calls to events are all unchecked.

## Notes
- No recorder yet, so no transcripts appear. The conversation view reads `Transcripts/<call id>.json` and has never been shown one.
- Left out of the mockup: the "who spoke when" strip, until there is a real transcript to draw.
- Call history starts with this build; earlier calls were never kept.
