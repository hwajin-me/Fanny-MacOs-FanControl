import Foundation

enum AppUpdate {
    static let repository = "hwajin-me/Fanny-MacOs-FanControl"
    static let latestReleaseURL = URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!

    static func isNewer(_ candidate: String, than current: String) -> Bool {
        func parts(_ value: String) -> [UInt64]? {
            let version = value.hasPrefix("v") ? String(value.dropFirst()) : value
            guard !version.isEmpty else { return nil }
            let segments = version.split(separator: ".", omittingEmptySubsequences: false)
            var result: [UInt64] = []
            for segment in segments {
                guard segment.utf8.allSatisfy({ (48...57).contains($0) }), let number = UInt64(segment) else { return nil }
                result.append(number)
            }
            return result
        }
        guard let lhs = parts(candidate), let rhs = parts(current) else { return false }
        for index in 0..<max(lhs.count, rhs.count) {
            let a = index < lhs.count ? lhs[index] : 0
            let b = index < rhs.count ? rhs[index] : 0
            if a != b { return a > b }
        }
        return false
    }

    static func isTrustedDownloadURL(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme == "https", components.host == "github.com",
              components.user == nil, components.password == nil, components.port == nil,
              components.query == nil, components.fragment == nil else { return false }
        let prefix = "/\(repository)/releases/download/"
        let path = components.percentEncodedPath
        // Reject encoded path separators, dot-segments and ambiguous spellings.
        guard path.hasPrefix(prefix), !path.contains("%"), !path.contains("//"),
              !path.split(separator: "/").contains(".."),
              !path.split(separator: "/").contains("."),
              path.dropFirst(prefix.count).split(separator: "/").count == 2 else { return false }
        return true
    }

    static func parse(_ data: Data) throws -> AppRelease {
        try JSONDecoder().decode(AppRelease.self, from: data)
    }
}

struct AppRelease: Decodable {
    let tagName: String
    let htmlURL: URL
    let body: String
    let draft: Bool
    let prerelease: Bool
    let assets: [Asset]

    struct Asset: Decodable {
        let name: String
        let downloadURL: URL
        let digest: String?

        enum CodingKeys: String, CodingKey {
            case name, digest
            case downloadURL = "browser_download_url"
        }

        var sha256: String? {
            guard let digest, digest.hasPrefix("sha256:") else { return nil }
            let hash = String(digest.dropFirst("sha256:".count))
            guard hash.count == 64, hash.utf8.allSatisfy({ (48...57).contains($0) || (65...70).contains($0) || (97...102).contains($0) }) else { return nil }
            return hash.lowercased()
        }
    }

    enum CodingKeys: String, CodingKey {
        case body, draft, prerelease, assets
        case tagName = "tag_name"
        case htmlURL = "html_url"
    }

    var dmgAsset: Asset? {
        assets.first { $0.name.lowercased().hasSuffix(".dmg") && AppUpdate.isTrustedDownloadURL($0.downloadURL) }
    }
}
