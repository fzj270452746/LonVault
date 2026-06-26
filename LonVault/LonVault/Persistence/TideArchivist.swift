//
//  TideArchivist.swift
//  LonVault
//
//  Keeps the explorer's profile safe between sessions. Reads once at launch,
//  writes whenever the run banks its rewards. JSON in the Documents directory
//  — durable, inspectable, and free of CoreData boilerplate while keeping the
//  same single-source-of-truth role the spec asks for.
//

import Foundation

/// The one keeper of persisted state. A single shared instance is enough for
/// a single-player game.
final class TideArchivist {

    static let shared = TideArchivist()

    private let fileName = "explorer_profile.json"
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    /// The live profile. Mutated through `commit(_:)` so writes stay paired
    /// with changes.
    private(set) var profile: ExplorerProfile

    private init() {
        encoder.outputFormatting = [.prettyPrinted]
        self.profile = TideArchivist.load(fileName: fileName, decoder: decoder) ?? ExplorerProfile()
    }

    /// Replace the profile and flush it to disk.
    func commit(_ updated: ExplorerProfile) {
        profile = updated
        save()
    }

    /// Convenience for in-place edits.
    func update(_ mutate: (inout ExplorerProfile) -> Void) {
        var working = profile
        mutate(&working)
        commit(working)
    }

    /// Wipe progress back to a fresh explorer (used by the settings reset).
    func resetProgress() {
        commit(ExplorerProfile())
    }

    // MARK: - Disk

    private static func fileURL(_ name: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent(name)
    }

    private static func load(fileName: String, decoder: JSONDecoder) -> ExplorerProfile? {
        let url = fileURL(fileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(ExplorerProfile.self, from: data)
    }

    private func save() {
        guard let data = try? encoder.encode(profile) else { return }
        try? data.write(to: TideArchivist.fileURL(fileName), options: [.atomic])
    }
}
