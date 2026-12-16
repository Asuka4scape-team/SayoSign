import Foundation

enum SourceOrder: String, Codable, CaseIterable {
    case manual, ascending, descending

    func arrange(_ input: [RepoSource]) -> [RepoSource] {
        let sorted = self == .manual ? input : input.sorted {
            $0.name.localizedStandardCompare($1.name) == (self == .ascending ? .orderedAscending : .orderedDescending)
        }
        return sorted.filter { $0.pinned == true } + sorted.filter { $0.pinned != true }
    }
}

enum CatalogOrder: String, CaseIterable {
    case original, az, za, newest, oldest

    func arrange(_ apps: [RepoApp]) -> [RepoApp] {
        switch self {
        case .original: return apps
        case .az, .za:
            return apps.sorted {
                $0.name.localizedStandardCompare($1.name) == (self == .az ? .orderedAscending : .orderedDescending)
            }
        case .newest, .oldest:
            let iso = ISO8601DateFormatter()
            let fractional = ISO8601DateFormatter()
            fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let day = ISO8601DateFormatter()
            day.formatOptions = [.withFullDate]
            func parse(_ raw: String) -> Date? {
                if raw.count == 10 { return day.date(from: raw) }
                return iso.date(from: raw) ?? fractional.date(from: raw)
            }
            return apps.map { ($0, parse($0.date)) }.sorted { lhs, rhs in
                switch (lhs.1, rhs.1) {
                case let (a?, b?): return self == .newest ? a > b : a < b
                case (_?, nil): return true
                default: return false
                }
            }.map { $0.0 }
        }
    }
}

struct SourceBackup: Codable {
    struct Entry: Codable {
        let url: String
        let pinned: Bool
    }
    var version = 1
    let order: SourceOrder
    let entries: [Entry]

    init(_ sources: [RepoSource], order: SourceOrder) {
        self.order = order
        entries = sources.map { Entry(url: $0.url, pinned: $0.pinned == true) }
    }

    static func link(_ raw: String) -> URL? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !value.contains(where: { $0.isWhitespace }),
              let url = URL(string: value.contains("://") ? value : "https://" + value),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil else { return nil }
        return url
    }
}
