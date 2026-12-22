import AppKit
import EventKit
import Observation

/// One meeting as the window shows it: a calendar event with the calls that
/// were its call, or a call no event claims.
struct MeetingEntry: Identifiable {
    /// Also the key its note is saved under, so it has to survive the event
    /// being renamed or moved.
    let id: String
    let title: String
    let start: Date
    let end: Date
    /// Where it happened, or that nobody scheduled it.
    let place: String
    var calls: [CallRecord] = []

    var minutes: Int { max(1, Int((end.timeIntervalSince(start) / 60).rounded())) }
}

/// The Mac's calendars, read through EventKit, joined with the calls Vitals saw.
/// Google and Exchange meetings arrive here when their account is in System
/// Settings; Vitals talks to no calendar service itself.
@Observable
@MainActor
final class MeetingCalendar {
    enum Access { case asking, granted, denied }

    private struct Event {
        let entry: MeetingEntry
        /// Everything a call link could be written in.
        let text: String
    }

    private(set) var access: Access = .asking
    /// No account beyond the Mac's own and iCloud, which is why a work
    /// calendar would look empty.
    private(set) var onlyLocal = false
    private(set) var month = Calendar.current.dateInterval(of: .month, for: .now)!
    private(set) var next: MeetingEntry?
    var day = Calendar.current.startOfDay(for: .now)

    private var events: [Event] = []
    @ObservationIgnored private let store = EKEventStore()
    @ObservationIgnored private var observers: [NSObjectProtocol] = []

    // MARK: Lifecycle

    /// Called when the window opens, never at launch: the permission prompt
    /// then has a calendar on screen to explain it.
    func open() async {
        if observers.isEmpty {
            // Push, no timer. Activation covers what no notification does: the
            // day rolling over, and access switched on in System Settings.
            for name in [Notification.Name.EKEventStoreChanged, NSApplication.didBecomeActiveNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    MainActor.assumeIsolated { self?.reload() }
                })
            }
        }
        if EKEventStore.authorizationStatus(for: .event) == .notDetermined {
            _ = try? await store.requestFullAccessToEvents()
            // A store made before the grant can go on answering with nothing.
            store.reset()
        }
        reload()
    }

    func close() {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
        observers = []
    }

    func reload() {
        MeetingStore.shared.refreshTranscripts()
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: access = .granted
        case .notDetermined: access = .asking
        default: access = .denied
        }
        guard access == .granted else { events = []; next = nil; return }
        onlyLocal = !store.sources.contains {
            $0.sourceType == .exchange || ($0.sourceType == .calDAV && $0.title != "iCloud")
        }
        // ponytail: read on the main thread. A month is quick; move it off if a
        // very full shared calendar ever makes paging hitch.
        events = read(month.start, month.end)
        let week = Calendar.current.date(byAdding: .day, value: 7, to: .now)!
        next = read(.now, week).map(\.entry).min { $0.start < $1.start }
    }

    // MARK: Moving around

    func show(_ date: Date) {
        day = Calendar.current.startOfDay(for: date)
        guard !month.contains(day) || day == month.end else { return }
        month = Calendar.current.dateInterval(of: .month, for: day)!
        reload()
    }

    /// Pages the month and lands on the same day number, or the month's last.
    func turn(by months: Int) {
        show(Calendar.current.date(byAdding: .month, value: months, to: day)!)
    }

    // MARK: Entries

    /// This month's meetings by the day they start on.
    var entries: [Date: [MeetingEntry]] {
        var all = events.map(\.entry)
        for call in MeetingStore.shared.calls where month.contains(call.start) {
            // `events` and the front of `all` line up index for index.
            if let i = events.firstIndex(where: { Self.isCall(call, of: $0) }) {
                all[i].calls.append(call)
            } else {
                // A Meet code names nothing a person would recognise.
                let meet = call.app == "Google Meet"
                all.append(MeetingEntry(id: "call-\(call.id)", title: meet ? call.app : call.room,
                                        start: call.start, end: call.end,
                                        place: meet ? "Not on your calendar" : "\(call.app), not on your calendar",
                                        calls: [call]))
            }
        }
        return Dictionary(grouping: all.sorted { $0.start < $1.start }) {
            Calendar.current.startOfDay(for: $0.start)
        }
    }

    /// The link alone is not enough: a weekly meeting keeps one Meet code for
    /// every week. The slack is for joining early and running over.
    private static func isCall(_ call: CallRecord, of event: Event) -> Bool {
        guard let link = call.link, event.text.contains(link) else { return false }
        return call.start < event.entry.end.addingTimeInterval(3600)
            && call.end > event.entry.start.addingTimeInterval(-1800)
    }

    // MARK: Reading events

    private func read(_ from: Date, _ to: Date) -> [Event] {
        // The same event in two calendars carries one identifier.
        var seen: Set<String> = []
        return store.events(matching: store.predicateForEvents(withStart: from, end: to, calendars: nil))
            .compactMap { Self.meeting($0) }
            // One that began before the range belongs to the range before.
            .filter { $0.entry.start >= from }
            .filter { seen.insert($0.entry.id).inserted }
    }

    private static let places: [(host: String, name: String)] = [
        ("meet.google.com/", "Google Meet"), ("zoom.us/", "Zoom"),
        ("teams.microsoft.com/", "Teams"), ("teams.live.com/", "Teams"), ("slack.com/huddle", "Slack huddle"),
    ]

    /// A meeting is a timed event with other people or a call link in it, that
    /// was not cancelled or declined. Birthdays, holidays and focus blocks are
    /// on the calendar too, and none of them is a meeting.
    private static func meeting(_ event: EKEvent) -> Event? {
        guard !event.isAllDay, event.status != .canceled,
              event.attendees?.contains(where: { $0.isCurrentUser && $0.participantStatus == .declined }) != true
        else { return nil }
        let text = [event.url?.absoluteString, event.location, event.notes].compactMap { $0 }.joined(separator: "\n")
        let call = places.first { text.contains($0.host) }?.name
        guard call != nil || event.hasAttendees else { return nil }

        // Every week of a repeating meeting shares one identifier, so those add
        // the occurrence. One-off meetings must not: theirs is just the start
        // time, and rescheduling would orphan the note.
        var id = "event-" + (event.calendarItemExternalIdentifier ?? event.calendarItemIdentifier)
        if event.hasRecurrenceRules || event.isDetached {
            id += "@\(Int(event.occurrenceDate.timeIntervalSince1970))"
        }
        let title = event.title ?? ""
        let location = event.location.flatMap { $0.isEmpty || $0.contains("://") ? nil : $0 }
        return Event(entry: MeetingEntry(id: id, title: title.isEmpty ? "Untitled meeting" : title,
                                         start: event.startDate, end: event.endDate,
                                         place: call ?? location ?? "No call link"),
                     text: text)
    }
}
