import Foundation

/// A throwaway stand-in for ~/Library/Application Support, removed when the test ends.
final class TemporaryFolder {
    let url = FileManager.default.temporaryDirectory.appending(path: "ClaudeProfileBarTests-\(UUID().uuidString)")

    init() throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }

    /// Creates a data folder holding `contents`, so a test can follow where it ends up.
    func makeFolder(_ name: String, contents: String) throws {
        let folder = url.appending(path: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try contents.write(to: folder.appending(path: "data"), atomically: true, encoding: .utf8)
    }

    func makeFile(_ name: String) throws {
        try Data().write(to: url.appending(path: name))
    }

    /// What `makeFolder` wrote into the folder now called `name`; nil if there's none.
    func contents(of name: String) -> String? {
        try? String(contentsOf: url.appending(path: name).appending(path: "data"), encoding: .utf8)
    }

    func exists(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: url.appending(path: name).path)
    }
}
