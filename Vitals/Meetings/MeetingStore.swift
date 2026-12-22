import AppKit
import Observation
import OSLog

/// One call `MeetingWatcher` saw, kept after it ended. This is what puts an
/// unscheduled huddle in the history: the calendar never knew about it.
struct CallRecord: Codable, Identifiable {
    var id = UUID()
    var app: String
    var room: String
    /// The part of the call's URL that names it (`meet.google.com/<code>`), and
    /// how a call finds its calendar event. Nil for a native app.
    var link: String?
    var start: Date
    var end: Date
}

/// What was said in one call. Nothing in Vitals writes these yet; the format is
/// here so the recorder has one to write to: `Transcripts/<call id>.json`.
struct Transcript: Codable {
    struct Line: Codable {
        var speaker: String
        /// Seconds into the call.
        var start: Double
        var end: Double
        var text: String
    }

    /// The speaker ID of the person at this Mac. Everyone else's is whatever
    /// the recorder numbered them.
    static let me = "me"

    /// Speaker ID to display name. Renaming a speaker edits this, never a line.
    var names: [String: String]
    var lines: [Line]

    func name(_ speaker: String) -> String {
        speaker == Self.me ? "You" : names[speaker] ?? speaker
    }
}

/// The meeting history Vitals keeps itself: calls, notes and transcripts, as
/// plain JSON under Application Support. Calendar events are not copied here —
/// the calendar already keeps them.
@Observable
@MainActor
final class MeetingStore {
    static let shared = MeetingStore()
    private nonisolated static let log = Logger(subsystem: "com.polkka.Vitals", category: "meetings")

    /// Shorter than this is a mis-click or a microphone test.
    private static let shortest: TimeInterval = 30
    /// Leaving and coming back within this is one call, not two.
    private static let rejoin: TimeInterval = 10 * 60

    private(set) var calls: [CallRecord] = []
    private(set) var notes: [String: String] = [:]
    private(set) var transcribed: Set<UUID> = []

    @ObservationIgnored private var live: Meeting?
    @ObservationIgnored private var savingNotes: Task<Void, Never>?
    @ObservationIgnored private let folder = URL.applicationSupportDirectory
        .appending(path: "Vitals/Meetings", directoryHint: .isDirectory)
    private var transcripts: URL { folder.appending(path: "Transcripts", directoryHint: .isDirectory) }

    private init() {
        calls = load([CallRecord].self, "calls.json") ?? []
        notes = load([String: String].self, "notes.json") ?? [:]
        refreshTranscripts()
        // Quitting mid-call still leaves the call in the history, and a note
        // typed in the last half second still reaches the disk.
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification,
                                               object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.callChanged(nil)
                self?.flushNotes()
            }
        }
    }

    // MARK: Calls

    /// Every change `MeetingWatcher` reports. The call that was up is over.
    func callChanged(_ next: Meeting?) {
        defer { live = next }
        guard let live else { return }
        let end = Date.now
        if let last = calls.last, last.app == live.app, last.room == live.room,
           live.startedAt.timeIntervalSince(last.end) < Self.rejoin {
            calls[calls.count - 1].end = end
        } else {
            guard end.timeIntervalSince(live.startedAt) >= Self.shortest else { return }
            calls.append(CallRecord(app: live.app, room: live.room, link: live.tabMatch,
                                    start: live.startedAt, end: end))
        }
        save(calls, "calls.json")
    }

    // MARK: Notes

    func setNote(_ text: String, for key: String) {
        notes[key] = text.isEmpty ? nil : text
        savingNotes?.cancel()
        savingNotes = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self?.flushNotes()
        }
    }

    func flushNotes() {
        guard savingNotes != nil else { return }
        savingNotes?.cancel(); savingNotes = nil
        save(notes, "notes.json")
    }

    // MARK: Transcripts

    func refreshTranscripts() {
        let files = (try? FileManager.default.contentsOfDirectory(at: transcripts,
                                                                  includingPropertiesForKeys: nil)) ?? []
        transcribed = Set(files.compactMap { UUID(uuidString: $0.deletingPathExtension().lastPathComponent) })
    }

    func transcript(for call: UUID) -> Transcript? {
        load(Transcript.self, "Transcripts/\(call.uuidString).json")
    }

    func save(_ transcript: Transcript, for call: UUID) {
        save(transcript, "Transcripts/\(call.uuidString).json")
        transcribed.insert(call)
    }

    // MARK: Disk

    private func load<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        let url = folder.appending(path: name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(type, from: data)
        } catch {
            // Set aside, not ignored: the next save would write an empty file
            // over whatever is still readable in this one.
            Self.log.error("\(name, privacy: .public) unreadable: \(error, privacy: .public)")
            try? FileManager.default.moveItem(at: url, to: url.appendingPathExtension("broken-\(Int(Date.now.timeIntervalSince1970))"))
            return nil
        }
    }

    private func save<T: Encodable>(_ value: T, _ name: String) {
        let url = folder.appending(path: name)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: url, options: .atomic)
        } catch {
            Self.log.error("\(name, privacy: .public) not saved: \(error, privacy: .public)")
        }
    }
}
