import XCTest
@testable import SayoSign

final class SourceOrderingTests: XCTestCase {
    private func repo(_ name: String, pinned: Bool = false) -> RepoSource {
        RepoSource(id: UUID(), url: "https://example.org/" + name, name: name,
                   iconURL: nil, lastRefresh: nil, apps: [], pinned: pinned)
    }

    private func app(_ name: String, _ date: String) -> RepoApp {
        RepoApp(sourceID: UUID(), name: name, bundleID: name, developer: "", subtitle: "",
                description: "", iconURL: "", version: "1", date: date, downloadURL: "",
                size: 0, tint: nil, screenshots: [])
    }

    func testPinnedFirstWithoutLosingManualOrder() {
        let rows = [repo("C"), repo("B", pinned: true), repo("A")]
        XCTAssertEqual(SourceOrder.manual.arrange(rows).map(\.name), ["B", "C", "A"])
        XCTAssertEqual(SourceOrder.ascending.arrange(rows).map(\.name), ["B", "A", "C"])
        XCTAssertEqual(SourceOrder.descending.arrange(rows).map(\.name), ["B", "C", "A"])
        XCTAssertEqual(rows.map(\.name), ["C", "B", "A"])
    }

    func testAppOrdersAndUnknownDates() {
        let rows = [app("C", ""), app("B", "2026-04-03"), app("A", "2026-04-03T01:00:00.500Z"),
                    app("D", "invalid")]
        XCTAssertEqual(CatalogOrder.original.arrange(rows), rows)
        XCTAssertEqual(CatalogOrder.az.arrange(rows).map(\.name), ["A", "B", "C", "D"])
        XCTAssertEqual(CatalogOrder.za.arrange(rows).map(\.name), ["D", "C", "B", "A"])
        XCTAssertEqual(CatalogOrder.newest.arrange(rows).map(\.name), ["A", "B", "C", "D"])
        XCTAssertEqual(CatalogOrder.oldest.arrange(rows).map(\.name), ["B", "A", "C", "D"])
    }

    func testBackupRoundTrip() throws {
        let rows = [repo("Z"), repo("A", pinned: true)]
        let data = try JSONEncoder().encode(SourceBackup(rows, order: .descending))
        let restored = try JSONDecoder().decode(SourceBackup.self, from: data)
        XCTAssertEqual(restored.entries.map(\.url), rows.map(\.url))
        XCTAssertEqual(restored.entries.map(\.pinned), [false, true])
        XCTAssertEqual(restored.order, .descending)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("\"apps\""))
    }

    func testLinks() {
        XCTAssertEqual(SourceBackup.link(" example.org/apps.json ")?.absoluteString, "https://example.org/apps.json")
        XCTAssertNil(SourceBackup.link("file:///private/example"))
        XCTAssertNil(SourceBackup.link("https://user:pass@example.org"))
        XCTAssertNil(SourceBackup.link("two words"))
    }
}
