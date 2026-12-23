import Foundation
import Testing
@testable import mini

@Suite struct ApplicationsTests {
    @Test func hiddenAppsAndHiddenLinksToAppsAreIncluded() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appending(path: UUID().uuidString)
        let root = base.appending(path: "Applications")
        let app = root.appending(path: "Editor.app")
        let target = base.appending(path: "Browser.app")
        let link = root.appending(path: "Browser.app")
        try fm.createDirectory(at: app, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }
        try fm.createDirectory(at: target, withIntermediateDirectories: false)
        try fm.createSymbolicLink(at: link, withDestinationURL: target)
        try #require(chflags(app.path, UInt32(UF_HIDDEN)) == 0)
        try #require(lchflags(link.path, UInt32(UF_HIDDEN)) == 0)

        let apps = Applications.enumerate(excluding: ("/mini.app", nil), roots: [root.path], named: [])
        #expect(apps.map(\.name).sorted() == ["Browser", "Editor"])
    }
}
