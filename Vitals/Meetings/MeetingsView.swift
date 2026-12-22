import AppKit
import SwiftUI

/// The Meetings window's content: the month on the left, the chosen day on the
/// right — its meetings as cards, then what was said and what you noted.
///
/// Selection is the text colour inverted rather than an accent, black on light
/// and white on dark: the notch's own look. Colour is left to the speakers, who
/// need telling apart.
struct MeetingsView: View {
    let calendar: MeetingCalendar
    let store: MeetingStore

    /// The chosen meeting. One from another day simply matches nothing there,
    /// and that day opens on its first.
    @State private var picked: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let paper = Color(nsColor: .windowBackgroundColor)

    var body: some View {
        let entries = calendar.entries
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 22) {
                MonthGrid(calendar: calendar, store: store, entries: entries)
                if let next = calendar.next { nextCard(next) }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(width: 256)
            .frame(maxHeight: .infinity)
            .background(Color.primary.opacity(0.04).ignoresSafeArea())

            dayPane(entries[calendar.day] ?? [])
        }
        .fontDesign(.rounded)
        .background(Self.paper.ignoresSafeArea())
        .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: calendar.day)
        .animation(reduceMotion ? nil : .snappy(duration: 0.22), value: picked)
    }

    // MARK: Next meeting

    /// The notch, hanging in the sidebar: square on top, rounded below.
    private func nextCard(_ next: MeetingEntry) -> some View {
        let today = Calendar.current.isDateInToday(next.start)
        return Button {
            picked = next.id
            calendar.show(next.start)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Next, \(today ? "at" : next.start.formatted(.dateTime.weekday(.wide))) \(next.start.formatted(date: .omitted, time: .shortened))")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.7))
                Text(next.title)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .background(.black, in: UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20))
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .padding(.horizontal, 6)
    }

    // MARK: The day

    private func dayPane(_ meetings: [MeetingEntry]) -> some View {
        let chosen = meetings.first { $0.id == picked } ?? meetings.first
        return VStack(alignment: .leading, spacing: 16) {
            Text(Calendar.current.isDateInToday(calendar.day) ? "Today"
                 : calendar.day.formatted(.dateTime.weekday(.wide).day().month(.wide)))
                .font(.system(size: 24, weight: .semibold))

            if calendar.access != .granted { accessNote }

            if let chosen {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 8)], spacing: 8) {
                    ForEach(meetings) { meeting in
                        MeetingCard(meeting: meeting, selected: meeting.id == chosen.id) { picked = meeting.id }
                    }
                }
                MeetingDetail(meeting: chosen, store: store)
                    .id(chosen.id)
            } else {
                emptyDay
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: Nothing to show

    @ViewBuilder private var accessNote: some View {
        VStack(alignment: .leading, spacing: 10) {
            if calendar.access == .asking {
                Text("Allow calendar access when macOS asks, and your meetings show up here.")
            } else {
                Text("Vitals can't read your calendar, so only calls it noticed itself are listed. Give it full access to bring in the rest.")
                softButton("Open Privacy settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")!)
                }
            }
        }
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var emptyDay: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("No meetings on this day.")
                .foregroundStyle(.secondary)
            if calendar.access == .granted, calendar.onlyLocal {
                Text("Missing your work calendar? Add its account in System Settings, under Internet Accounts, with Calendars switched on.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                softButton("Open Internet Accounts") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")!)
                }
            }
            if !Calendar.current.isDateInToday(calendar.day) {
                softButton("Back to today") { calendar.show(.now) }
            }
        }
    }

    private func softButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .fontWeight(.medium)
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.primary.opacity(0.08), in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
    }
}

// MARK: - Month

private struct MonthGrid: View {
    let calendar: MeetingCalendar
    let store: MeetingStore
    let entries: [Date: [MeetingEntry]]

    private var weekdays: [String] {
        let names = Calendar.current.veryShortStandaloneWeekdaySymbols
        let first = Calendar.current.firstWeekday - 1
        return Array(names[first...] + names[..<first])
    }

    /// The month's days, led by the blanks that put the first under its weekday.
    private var cells: [Date?] {
        let cal = Calendar.current
        let start = calendar.month.start
        let blanks = (cal.component(.weekday, from: start) - cal.firstWeekday + 7) % 7
        let count = cal.range(of: .day, in: .month, for: start)?.count ?? 30
        return Array(repeating: nil, count: blanks)
            + (0..<count).map { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 2) {
                Button { calendar.show(.now) } label: {
                    Text(calendar.month.start.formatted(.dateTime.month(.wide).year()))
                        .font(.system(size: 16, weight: .semibold))
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .pointerStyle(.link)
                .keyboardShortcut("t")
                .help("Go to today")
                Spacer()
                arrow("chevron.left", "Previous month", key: "[", by: -1)
                arrow("chevron.right", "Next month", key: "]", by: 1)
            }
            .padding(.leading, 6)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 2) {
                ForEach(Array(weekdays.enumerated()), id: \.offset) { _, name in
                    Text(name)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        DayCell(day: day, meetings: entries[day] ?? [], kept: isKept(entries[day] ?? []),
                                selected: day == calendar.day) { calendar.show(day) }
                    } else {
                        Color.clear.frame(height: 36)
                    }
                }
            }
        }
    }

    /// Whether any of the day's meetings has something of yours behind it.
    private func isKept(_ meetings: [MeetingEntry]) -> Bool {
        meetings.contains { meeting in
            store.notes[meeting.id] != nil || meeting.calls.contains { store.transcribed.contains($0.id) }
        }
    }

    private func arrow(_ symbol: String, _ label: String, key: KeyEquivalent, by step: Int) -> some View {
        Button { calendar.turn(by: step) } label: {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 28, height: 28)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .keyboardShortcut(key)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// A day, with a bar as long as its meetings were. The bar is faint until there
/// is a note or a transcript behind it.
private struct DayCell: View {
    let day: Date
    let meetings: [MeetingEntry]
    let kept: Bool
    let selected: Bool
    let action: () -> Void

    @State private var hovered = false

    private var summary: String {
        guard !meetings.isEmpty else { return "No meetings" }
        let minutes = meetings.reduce(0) { $0 + $1.minutes }
        return "\(meetings.count) \(meetings.count == 1 ? "meeting" : "meetings"), \(minutes) min"
            + (kept ? ", with notes" : "")
    }

    var body: some View {
        let today = Calendar.current.isDateInToday(day)
        Button(action: action) {
            VStack(spacing: 3) {
                Text(day.formatted(.dateTime.day()))
                    .font(.system(size: 13, weight: today ? .bold : .regular))
                    .monospacedDigit()
                Capsule()
                    .frame(width: meetings.isEmpty ? 0
                           : min(20, 5 + CGFloat(meetings.reduce(0) { $0 + $1.minutes }) / 8), height: 3)
                    .opacity(kept ? 0.85 : 0.35)
            }
            .foregroundStyle(selected ? MeetingsView.paper : Color.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 36)
            .background(Color.primary.opacity(selected ? 1 : hovered ? 0.07 : 0), in: .rect(cornerRadius: 12))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .onHover { hovered = $0 }
        .help(summary)
        .accessibilityLabel("\(day.formatted(date: .complete, time: .omitted)). \(summary)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - Meeting

private struct MeetingCard: View {
    let meeting: MeetingEntry
    let selected: Bool
    let action: () -> Void

    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                Text("\(meeting.start.formatted(date: .omitted, time: .shortened)), \(meeting.minutes) min")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .opacity(0.75)
            }
            .foregroundStyle(selected ? MeetingsView.paper : Color.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(Color.primary.opacity(selected ? 1 : hovered ? 0.1 : 0.05), in: .rect(cornerRadius: 16))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .onHover { hovered = $0 }
        .help(meeting.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Where it was, what was said if a transcript exists, and your note — which
/// stays in view under a long conversation rather than behind a tab.
private struct MeetingDetail: View {
    let meeting: MeetingEntry
    let store: MeetingStore

    private struct Recording: Identifiable {
        let id: UUID
        var transcript: Transcript
    }

    @State private var recordings: [Recording] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(meeting.place)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            if !recordings.isEmpty {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(recordings) { item in
                            Conversation(transcript: item.transcript) { speaker, name in
                                rename(speaker, to: name, in: item.id)
                            }
                        }
                    }
                }
            }
            note.frame(maxHeight: recordings.isEmpty ? .infinity : 112)
        }
        .task(id: store.transcribed) {
            recordings = meeting.calls
                .filter { store.transcribed.contains($0.id) }
                .compactMap { call in
                    store.transcript(for: call.id).map { Recording(id: call.id, transcript: $0) }
                }
        }
    }

    private var note: some View {
        let text = Binding(get: { store.notes[meeting.id] ?? "" },
                           set: { store.setNote($0, for: meeting.id) })
        return TextEditor(text: text)
            .font(.system(size: 14, design: .rounded))
            .lineSpacing(3)
            .scrollContentBackground(.hidden)
            .overlay(alignment: .topLeading) {
                if text.wrappedValue.isEmpty {
                    Text(meeting.start > .now ? "What do you want to bring up?" : "Add a note")
                        .foregroundStyle(.secondary)
                        // Where the editor puts its first character.
                        .padding(.leading, 5)
                        .allowsHitTesting(false)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 12)
            .background(Color.primary.opacity(0.05), in: .rect(cornerRadius: 16))
            .accessibilityLabel("Note for \(meeting.title)")
    }

    private func rename(_ speaker: String, to name: String, in call: UUID) {
        guard let i = recordings.firstIndex(where: { $0.id == call }) else { return }
        recordings[i].transcript.names[speaker] = name
        store.save(recordings[i].transcript, for: call)
    }
}

/// A transcript as the conversation it was: you on the right, everyone else on
/// the left, each in their own tint, named only when the speaker changes.
private struct Conversation: View {
    let transcript: Transcript
    let rename: (String, String) -> Void

    @State private var editing: Int?
    @State private var draft = ""
    @FocusState private var focused: Bool

    private static let tints: [Color] = [.teal, .orange, .pink, .blue, .green, .purple]

    private func tint(_ speaker: String) -> Color {
        let others = transcript.names.keys.filter { $0 != Transcript.me }.sorted()
        return Self.tints[(others.firstIndex(of: speaker) ?? 0) % Self.tints.count]
    }

    var body: some View {
        ForEach(Array(transcript.lines.enumerated()), id: \.offset) { i, line in
            let mine = line.speaker == Transcript.me
            VStack(alignment: mine ? .trailing : .leading, spacing: 3) {
                if i == 0 || transcript.lines[i - 1].speaker != line.speaker { name(line.speaker, at: i) }
                Text(line.text)
                    .foregroundStyle(mine ? MeetingsView.paper : Color.primary)
                    .textSelection(.enabled)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(mine ? Color.primary : tint(line.speaker).opacity(0.18), in: .rect(cornerRadius: 18))
                    .help(Duration.seconds(line.start).formatted(.time(pattern: .minuteSecond)))
            }
            .padding(mine ? .leading : .trailing, 60)
            .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
        }
    }

    @ViewBuilder private func name(_ speaker: String, at line: Int) -> some View {
        if speaker == Transcript.me {
            Text("You").font(.system(size: 12)).foregroundStyle(.secondary).padding(.horizontal, 6)
        } else if editing == line {
            TextField("Name", text: $draft)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 12))
                .frame(width: 150)
                .focused($focused)
                .onAppear { focused = true }
                .onSubmit { commit(speaker) }
                .onExitCommand { editing = nil }
                .onChange(of: focused) { if !focused { commit(speaker) } }
        } else {
            Button {
                draft = transcript.name(speaker)
                editing = line
            } label: {
                Text(transcript.name(speaker))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .pointerStyle(.link)
            .help("Rename in this meeting")
        }
    }

    /// Return and losing focus both land here; the first one through wins.
    private func commit(_ speaker: String) {
        guard editing != nil else { return }
        editing = nil
        let name = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { rename(speaker, name) }
    }
}
