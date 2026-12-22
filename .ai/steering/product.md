# Vitals — Product

## What it is

A personal macOS notch app for a MacBook Air 13" M3. It turns the notch into an
ambient status surface: silent at rest, a brief pill when something happens, a
full panel on hover.

Single user, single machine. Not a product, not shipped, no App Store.

## Who it's for

One developer, working in Xcode on a fanless 16GB M3 Air, whose real daily pain
is the machine throttling itself before a build finishes. Fanless is the whole
problem: the die climbs, the clocks come down, and nothing on screen says so.
Memory pressure was the original guess at this and turned out not to be it.

## Notch State

Every shape the notch can take. Three exclusive categories, split by **who
acted** and **how the state ends**, plus Extensions that accompany one of those
states without taking it over.

| | Who acted | How it ends |
|---|---|---|
| **Interactions** | You did | When you leave the shape |
| **Events** | The machine did | On its own clock |
| **Activities** | Work you started | When the work ends |

**Extensions** are the compositional exception to the table. A condition begins
and ends on its source's lifecycle, while the current Idle, Event or Activity
keeps its own lifecycle and content.

**Idle** is the floor: the notch's base state at its physical size, showing
nothing. Everything returns to it — except an Activity, which *replaces* it as
the resting state for as long as the work runs. An Extension may still grow
Idle outboard without replacing that floor.

**Glow** is the one thing that outlives its state. An Event announces a
crossing and leaves; where the condition behind it is still true, the notch
edge nearest that subsystem stays lit until its all-clear. Heat is always the
left edge, load always the right — the side is the identity, so a glance says
which subsystem is talking before you read anything.

---

### Interactions

- **Peek** — the pointer rests on the notch and it answers with the stats worth a glance
- **Panel** — peek opens downward into a surface you can actually work in. It
  opens on whichever page has something happening, in this order: **File Tray**
  when it holds a file or one is being dragged in, then **Meeting** while a call
  is live, then **Now Playing** while something is playing, then **Clipboard**
  as the floor. Decided fresh on every open; the last page is not remembered.
  - **File Tray** — a drop box that holds files and hands them to AirDrop
  - **Meeting** — a feature page, always there. With no call it says "No
    meeting" and the whole page becomes the way to past ones: a press opens the
    Meetings window. During a call it is the way back: after sharing a screen or an
    hour in another window the call is buried under something, so the page names
    it — app, room (the Meet code, or the call window's title) and elapsed time — and
    clicking the app tile or the room brings that exact window forward. No
    buttons, no source line: the tile and the name are the controls, and
    hovering them underlines the name and slides a return arrow in on its left.
  - **Clipboard** — a feature page, always there, and the one the panel opens
    on when nothing above it is happening. The latest copy in a card a
    third of the slot wide, the three before it as rows in the rest, each with
    its age; a check marks whichever one a paste would give you now. Pressing
    one pastes it into the app you were typing in and closes the panel; ⌥
    copies it back without pasting and leaves the panel open. Pressing a row
    swaps it with the card — the two glide past each other into each other's
    place — so the card always shows what a paste would give you; the rest of
    the list keeps its order. Kept in memory only, twenty
    deep, and anything a password manager marks concealed is never kept.
  - **Battery Status** — the numbers behind peek's one-line summary
  - **Thermal Detail** — the die behind peek's one rounded degree: where the
    heat sits (P-cores, E-cores, GPU), how many degrees are left before the
    machine starts paying in clocks, and how much room memory has left.
    Reached by clicking peek's left flank, the same way the battery row is
    reached by clicking peek's summary — a stat you glanced at, opened up.
    Memory appears *here and only here*: it is a number you went looking for,
    with no threshold, no pill and no glow behind it, so it does not reopen the
    question of whether memory is worth watching. It is not.
  - **Network Detail** — the link behind peek's two rates: the rate the radio
    negotiated, how strong the signal is, which band and channel it sits on,
    and whether a VPN is carrying it. Reached by clicking peek's network row,
    the same way the other two readouts are reached. The rates alone say the
    network is slow; these say whether that is the link, the signal, or nothing
    to do with the radio at all. The network's *name* is deliberately absent —
    reading the SSID costs the Location grant from macOS 14 on, and the panel
    is not worth a permission prompt.

### Events

- **Power**
  - **Battery Charged** — the pack reached full and the machine is running on the adapter
  - **Charging Started** — the charger was just plugged in, whether or not the pack is taking current yet.
    A charge runs once along the display, from the bottom-left corner up the left
    edge and across the top into the notch. That arrival grows the notch to twice
    the housing: a plug on the left, a bolt on the right, and "Plugged In, Charging"
    under the housing. When the charge arrives the notch glows yellow and pulses
    for as long as the pill holds — the whole edge together, not a swell running
    around it. It holds about six seconds. Full stays the one-row pill.
- **Thermal**
  - **Elevated** — macOS entered `.fair`; silently lights the left edge orange
  - **Thermal Caution** — macOS entered `.serious`; announces the transition and
    keeps the left edge glowing orange
  - **Throttling Active** — macOS entered `.critical`; announces the transition
    with a red temperature icon while the persistent edge remains orange
  - **Cooling Down** — macOS returned to `.nominal` after a presented Caution or
    Throttling Event; you can stop waiting, and the left edge goes dark
- **CPU**
  - **Caution** — sustained load, long enough that it is the machine and not a blip; lights the right edge
  - The right edge goes dark when load releases, but CPU telemetry does not call
    that “finished”: a process reports its exact outcome through Commands.
- **Connections**
  - **Apple Accessory Connected** — a first-party device, drawn as itself
  - **Generic Accessory Connected** — everything else, drawn by what kind of thing it is
    - with Battery — the level arrives with it, shown as a ring
    - without Battery — no level to report, so the Bluetooth mark stands in
  - **Audio Lost** — sound fell off a headset back onto the built-in speakers.
    You did not choose this; the battery did, and the room can hear you now. The
    speaker glyph's wave count carries the output volume, because how loudly is
    half the news. An output you switched to yourself is not filed here — you
    already know, and a pill for it would be noise.
- **Xcode**
  - **Build Failed** and **Build Succeeded** — the run you walked away from is
    done. The same grown pill as an agent turn: Xcode's icon large on the left,
    a tick as large on the right (green for succeeded, red for failed), and one
    line under the housing — "Succeeded - 12m 23s", or Failed, with the time the
    notch actually saw the run take. The outline glows Xcode blue either way;
    the tick is what says how it ended. It holds about six seconds. A run you
    cancelled yourself is not this: you already know you stopped it, and a
    verdict of its own would be a third word spent on news nobody was waiting for.
- **Agents**
  - **Task Finished** — Claude Code or Cursor stopped working a turn and the
    answer is waiting. A two-flank pill grown to twice the
    housing's height: the agent's own mark, large, on the left and a green check
    as large on the right, each against the camera housing, and "Claude task
    finished" in small type under the housing between them. Each glyph has one
    margin of black on its three open sides — above, below and outboard — and the
    caption's baseline sits that same margin off the bottom, with an outline glow in the agent's
    colour (Claude orange, Cursor silver) running left to right around the edge.
    It holds about six seconds. Only a turn that ended normally says it — Claude's `Stop`, Cursor's
    `stop` with status `completed`; a failure, an abort or a closed session
    stays silent. The Claude Extension icon goes out at the same moment.
- **Commands**
  - **Reported Event** — a process says what happened in kebab-case, split over
    the two flanks as subject and outcome (`tests-passed` → `Tests · Passed`).
    Explicit reports are facts, so they are not thresholded or rate-limited.

Every Event has a side. Two on the same side: the newer one replaces what is
there. Two on different sides: both show at once.

An Event arriving during an Activity borrows the notch for its lifetime, then
hands it straight back — the Activity returns if the work is still running, and
the notch falls to Idle if it finished meanwhile.

### Activities

- **Xcode**
  - **Build In Progress** — what is running; enriched with Xcode's live task
    count whenever the Accessibility grant allows the toolbar to be read
- **Meeting**
  - **Meeting In Progress** — a call is live: Google Meet or a Slack Huddle in
    Chrome, Arc or Safari, or the FaceTime, Slack or Discord app. That app has
    the microphone open and a room to name.
    You joined it, and it ends when you leave, so it is work you started and
    replaces Idle as the resting state while it lasts. Left flank: the call app's
    own icon — a video glyph for Meet, which has none — with a green live dot,
    centred between the bezel and the housing. Right
    flank: the time on the call, coarse — `42s`, `1m`, `15m`, then whole hours
    `1h+`, `12h+` — so it only changes when that text does. No mic status — these apps hold the microphone open while you are
    muted, so mute cannot be read, and a "mic on" would be true for the whole
    call. It ends when the microphone closes; a call that proves otherwise is a
    bug here, not a reason to poll. The Meeting page behind it is where the room
    is named and reached.
- **Commands**
  - **Reported Activity** — long-running work explicitly opens a lifecycle and
    closes it when done. It shows that it is running but invents no progress;
    multiple process IDs stack, with the newest visible and the previous one
    resuming when it stops.

### Extensions

Extensions add one icon beyond the current horizontal state; they never replace
it and never take one of an Event's sided flanks. The first Extension to become
active takes the preferred right edge. A second takes the left edge. When the
earlier one ends, the survivor moves to the right. Interactions hide these
outboard icons because Peek already has room for richer condition summaries and
Panel is that Interaction opened further.

- **Claude In Progress** — Claude Code is processing the current turn. A
  `UserPromptSubmit` hook begins it; `Stop`, `StopFailure` or `SessionEnd` ends
  it. Overlapping Claude sessions collapse into one icon and cannot clear one
  another. Its mark is Claude's own burst, alive while the turn runs: the spokes
  draw in and push back out around the ring, over a much slower turn. It is the
  one thing in the notch that moves on its own clock. The motion is in the
  spokes, not the rotation — a mark whose revolutions you can follow is a
  spinner, and a condition that lasts minutes must not read as one.
- **VPN Connected** — a real tunnel interface is up with an address. Telemetry
  owns both edges of the lifecycle; it is not an Event and has no timer. Its
  mark is the word in a box, the way iOS marks the same condition — no lock and
  no shield, both of which already mean "encrypted" rather than "routed
  elsewhere". Peek draws the same badge in its network row.

---

## Meetings window

The one surface that is not the notch, besides Settings. A month and what was
said in it does not fit in three notch heights, and it is looked up at a desk
rather than glanced at. It opens only when asked for: **Meetings** in the
notch's right-click menu, or the Meeting page while no call is on.

- **The month** — a bar under each day as long as its meetings were, faint until
  something of yours is behind it: a note or a transcript.
- **The day** — its meetings as cards. Calendar events count when they are timed
  and have other people or a call link, and were not cancelled or declined, so
  birthdays and focus blocks stay out. A call Vitals saw that no event claims is
  listed too, marked as not on the calendar.
- **The meeting** — a note you type, always in view, before and after the call.
  A call with a transcript shows it above the note as a conversation, and its
  speakers can be renamed. Nothing records calls yet.

The calendar is read, never written.
