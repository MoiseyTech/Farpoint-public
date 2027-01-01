import Foundation

/// The app was called Smart Timer until 0.12.1. Its statistics are copied, never moved, so the old folder stays as it was.
public enum FormerName {
    /// Says which folder to use. If copying fails it is the old one, so that nobody starts from zero by mistake.
    public static func bring(from old: URL, to new: URL, files: FileManager = .default) -> URL {
        guard !files.fileExists(atPath: new.path), files.fileExists(atPath: old.path) else { return new }
        // The copy gets its name only when it is whole.
        let half = new.deletingLastPathComponent().appendingPathComponent(".\(new.lastPathComponent)-\(UUID())")
        do {
            try files.copyItem(at: old, to: half)
            try files.moveItem(at: half, to: new)
            return new
        } catch {
            try? files.removeItem(at: half)
            return old
        }
    }
}
