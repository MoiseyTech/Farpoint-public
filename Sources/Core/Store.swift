import Foundation

struct SavedData: Codable, Equatable {
    var sessions: [StudySession] = []
    var puzzle = CubePuzzle()
    /// Optional because files from version 0.1 do not have it.
    var journey: Journey?
    /// Optional because files from before version 0.5 do not have it.
    var breaks: [Rest]?
    /// Optional because files from before version 0.9 do not have them.
    var notes: [Note]?
    var phone: [Moment]?
    /// What was planned each time. Optional because files from before version 0.10 do not have it.
    var goals: [Goal]?
    /// The running session as of the last save, so a crash loses a minute at most.
    var unfinished: StudySession?
}

/// Keeps everything in one readable JSON file on this Mac, with a copy for each of the last days.
struct Store {
    static let backupsKept = 30

    let file: URL
    let backups: URL

    init(folder: URL) {
        file = folder.appendingPathComponent("data.json")
        backups = folder.appendingPathComponent("Backups")
    }

    /// The saved data. If the file is missing or damaged, the newest good copy takes its place.
    func load() -> SavedData {
        if let data = read(file) { return data }
        if FileManager.default.fileExists(atPath: file.path) {
            // Set an unreadable file aside rather than write over it.
            let name = "data-unreadable-\(Int(Date().timeIntervalSince1970)).json"
            try? FileManager.default.moveItem(
                at: file, to: file.deletingLastPathComponent().appendingPathComponent(name))
        }
        return backupFiles().reversed().lazy.compactMap(read).first ?? SavedData()
    }

    func save(_ data: SavedData, today: Date = Date()) throws {
        try FileManager.default.createDirectory(at: backups, withIntermediateDirectories: true)
        let raw = try Self.encoder.encode(data)
        try raw.write(to: file, options: .atomic)

        // The minute by minute saves of a running session do not need a copy.
        let copy = backups.appendingPathComponent("data-\(Self.day(today)).json")
        guard data.unfinished == nil || !FileManager.default.fileExists(atPath: copy.path) else { return }
        try raw.write(to: copy, options: .atomic)
        for old in backupFiles().dropLast(Self.backupsKept) { try? FileManager.default.removeItem(at: old) }
    }

    /// Oldest first. Only files this app named, so nothing else in the folder is touched.
    private func backupFiles() -> [URL] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: backups.path)) ?? []
        return names.filter { $0.range(of: #"^data-\d{4}-\d{2}-\d{2}\.json$"#, options: .regularExpression) != nil }
            .sorted().map { backups.appendingPathComponent($0) }
    }

    private func read(_ url: URL) -> SavedData? {
        guard let raw = try? Data(contentsOf: url), var data = try? Self.decoder.decode(SavedData.self, from: raw) else { return nil }
        if let unfinished = data.unfinished {
            data.sessions.append(unfinished)
            data.unfinished = nil
        }
        return data
    }

    private static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()
}
