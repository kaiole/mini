import Foundation
import MiniCore
import Testing
@testable import mini

@Suite struct FolderIndexTests {
    private let fm = FileManager.default
    private let root: URL

    init() throws {
        // The standard temporary path starts with /var, itself a symlink on macOS.
        let values = try fm.temporaryDirectory.resourceValues(forKeys: [.canonicalPathKey])
        root = URL(filePath: try #require(values.canonicalPath)).appending(path: UUID().uuidString)
    }

    private func create(_ folders: String...) throws {
        for path in folders {
            try fm.createDirectory(at: root.appending(path: path), withIntermediateDirectories: true)
        }
    }

    private func patterns(_ include: [String], excluding exclude: [String] = []) -> FolderSearch {
        var patterns = FolderSearch()
        patterns.include = include.map { root.path + "/" + $0 }
        patterns.exclude = exclude.map { root.path + "/" + $0 }
        return patterns
    }

    @Test func matchesOnlyRequestedLevelsAndDeduplicatesOverlappingPaths() throws {
        defer { try? fm.removeItem(at: root) }
        try create("school/2025/Math/Notes", "school/2026/Robotics", "work/Team/projects/Mini",
                   "work/Team/Other", "literal/Child")
        let scan = FolderScan(patterns(["school/*/*", "school/2025/Math/", "work/*/projects/*", "literal", "missing"]))
        #expect(scan.paths == ["literal", "school/2025/Math", "school/2026/Robotics", "work/Team/projects/Mini"]
            .map { root.path + "/" + $0 })
        #expect(FolderScan(patterns([])).paths.isEmpty)
    }

    @Test func excludesWholeSubtreesEvenForMoreSpecificIncludes() throws {
        defer { try? fm.removeItem(at: root) }
        try create("Work/Archive/Old", "Work/Archives/Keep", "Personal/Archive/Notes", "School/Math")
        let scan = FolderScan(patterns(["Work/Archive/Old", "*/*/*", "School/*"], excluding: ["*/archive", "School"]))
        #expect(scan.paths == [root.path + "/Work/Archives/Keep"])
    }

    @Test func skipsFilesHiddenDescendantsPackagesAndSymlinks() throws {
        defer { try? fm.removeItem(at: root) }
        try create("Visible/.hidden", ".dot/Child", "Secret/Child", "Editor.app/Contents", "Target/Child")
        try Data().write(to: root.appending(path: "README.md"))
        try fm.createSymbolicLink(at: root.appending(path: "Link"), withDestinationURL: root.appending(path: "Target"))
        try #require(chflags(root.appending(path: "Secret").path, UInt32(UF_HIDDEN)) == 0)
        let scan = FolderScan(patterns(["*", "*/*", "*/.hidden", "Link/Child", "Editor.app/Contents", "README.md"]))
        #expect(scan.paths == ["Target", "Target/Child", "Visible"].map { root.path + "/" + $0 })
        #expect(FolderScan(patterns([".dot/*"])).paths == [root.path + "/.dot/Child"])
    }

    @Test func reportsDeniedAccessWithoutLosingOtherMatchesOrReadingExcludedTrees() throws {
        defer { try? fm.removeItem(at: root) }
        try create("Shared/Notes", "Private")
        let path = root.appending(path: "Private").path
        try fm.setAttributes([.posixPermissions: 0], ofItemAtPath: path)
        defer { try? fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: path) }
        let scan = FolderScan(patterns(["*/*"]))
        #expect(scan.denied == path)
        #expect(scan.paths == [root.path + "/Shared/Notes"])
        #expect(FolderScan(patterns(["*/*"], excluding: ["Private"])).denied == nil)
    }

    @MainActor @Test func returnRechecksTheSelectedFolderAndItsAncestors() async throws {
        defer { try? fm.removeItem(at: root) }
        try create("Work/Project", "Archive/Project")
        let index = FolderIndex()
        index.configure(patterns(["*/*"], excluding: ["Archive"]), visible: true)
        await index.scan?.value
        let entry = try #require(index.catalog.entries.first)
        let project = root.appending(path: "Work/Project")
        let archive = root.appending(path: "Archive")
        #expect(entry.action == .openDiscoveredFolder(project.path))
        #expect(index.canOpen(project.path))

        try fm.removeItem(at: project)
        try fm.createSymbolicLink(at: project, withDestinationURL: archive)
        #expect(!index.canOpen(project.path))

        let work = root.appending(path: "Work")
        try fm.removeItem(at: work)
        try fm.createSymbolicLink(at: work, withDestinationURL: archive)
        #expect(fm.fileExists(atPath: project.path))
        #expect(!index.canOpen(project.path))
        try fm.removeItem(at: work)
        try create("Work/Project")
        #expect(index.canOpen(project.path))
        index.configure(patterns(["*/*"], excluding: ["Work"]), visible: true)
        #expect(!index.canOpen(project.path))
        await index.scan?.value
    }

    @MainActor @Test func refreshesOffTheLaunchPathAndDiscardsObsoleteScans() async throws {
        defer { try? fm.removeItem(at: root) }
        try create("Work/Mini", "Books/Swift")
        let index = FolderIndex()
        var changes = 0
        index.onChange = { changes += 1 }
        index.configure(patterns(["Work/*"]), visible: false)
        #expect(index.scan == nil)
        index.refreshIfNeeded()
        await index.scan?.value
        #expect(index.catalog.entries.map(\.title) == ["Mini"])
        index.refresh()
        await index.scan?.value
        #expect(changes == 1)

        try create("Work/Other")
        try fm.removeItem(at: root.appending(path: "Work/Mini"))
        index.refreshIfNeeded()
        await index.scan?.value
        #expect(index.catalog.entries.map(\.title) == ["Mini"])
        index.refresh()
        await index.scan?.value
        #expect(index.catalog.entries.map(\.title) == ["Other"])
        #expect(changes == 2)

        index.configure(patterns(["Books/*"]), visible: true)
        let obsolete = index.scan
        index.configure(patterns(["Work/*"], excluding: ["Work/Other"]), visible: true)
        await index.scan?.value
        await obsolete?.value
        #expect(index.catalog.entries.isEmpty)
        #expect(changes == 3)
        index.configure(patterns(["Books/*"]), visible: true)
        await index.scan?.value
        #expect(index.catalog.entries.map(\.title) == ["Swift"])
        index.configure(FolderSearch(), visible: true)
        #expect(index.catalog.entries.isEmpty)
        #expect(index.scan == nil)
    }
}
