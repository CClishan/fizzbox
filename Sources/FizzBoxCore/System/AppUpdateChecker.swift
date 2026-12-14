import Foundation

public struct SemanticVersion: Comparable, Equatable, Hashable, Sendable {
    public let major: Int
    public let minor: Int
    public let patch: Int

    public init?(_ raw: String) {
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") {
            text.removeFirst()
        }
        if let cut = text.firstIndex(where: { $0 == "-" || $0 == "+" }) {
            text = String(text[..<cut])
        }
        guard !text.isEmpty else { return nil }
        let parts = text.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        let numbers = parts.compactMap { Int($0) }
        guard numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }) else { return nil }
        major = numbers[0]
        minor = numbers.count > 1 ? numbers[1] : 0
        patch = numbers.count > 2 ? numbers[2] : 0
    }

    public static func < (lhs: SemanticVersion, rhs: SemanticVersion) -> Bool {
        (lhs.major, lhs.minor, lhs.patch) < (rhs.major, rhs.minor, rhs.patch)
    }
}

public struct AppUpdateInfo: Equatable, Sendable {
    public let version: String
    public let tagName: String
    public let releaseURL: URL
    public let downloadURL: URL?

    public init(version: String, tagName: String, releaseURL: URL, downloadURL: URL?) {
        self.version = version
        self.tagName = tagName
        self.releaseURL = releaseURL
        self.downloadURL = downloadURL
    }
}

public enum AppUpdateState: Equatable, Sendable {
    case idle(currentVersion: String)
    case checking(currentVersion: String)
    case upToDate(currentVersion: String)
    case available(currentVersion: String, latest: AppUpdateInfo)
    case failed(currentVersion: String)
}

public enum AppUpdateChecker {
    public static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/CClishan/fizzbox/releases/latest")!

    public static var currentAppVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.3.5"
    }

    public static func parseRelease(data: Data, currentVersion: String) -> AppUpdateState {
        guard let payload = try? JSONDecoder().decode(ReleasePayload.self, from: data),
              !payload.tagName.isEmpty,
              !payload.htmlURL.isEmpty,
              let releaseURL = URL(string: payload.htmlURL),
              let latestVersion = SemanticVersion(payload.tagName),
              let installedVersion = SemanticVersion(currentVersion) else {
            return .failed(currentVersion: currentVersion)
        }

        let downloadURL = payload.assets?.compactMap { asset -> URL? in
            guard let url = URL(string: asset.browserDownloadURL),
                  url.pathExtension.lowercased() == "dmg" else { return nil }
            return url
        }.first

        let info = AppUpdateInfo(
            version: displayVersion(payload.tagName),
            tagName: payload.tagName,
            releaseURL: releaseURL,
            downloadURL: downloadURL
        )

        if latestVersion > installedVersion {
            return .available(currentVersion: currentVersion, latest: info)
        }
        return .upToDate(currentVersion: currentVersion)
    }

    public static func fetchLatestState(
        currentVersion: String,
        session: URLSession = .shared
    ) async -> AppUpdateState {
        var request = URLRequest(url: latestReleaseAPIURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 8
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("FizzBox/\(currentVersion)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return .failed(currentVersion: currentVersion)
            }
            return parseRelease(data: data, currentVersion: currentVersion)
        } catch {
            return .failed(currentVersion: currentVersion)
        }
    }

    private static func displayVersion(_ tagName: String) -> String {
        var text = tagName.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.hasPrefix("v") || text.hasPrefix("V") {
            text.removeFirst()
        }
        return text
    }

    private struct ReleasePayload: Decodable {
        let tagName: String
        let htmlURL: String
        let assets: [ReleaseAsset]?

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
            case htmlURL = "html_url"
            case assets
        }
    }

    private struct ReleaseAsset: Decodable {
        let browserDownloadURL: String

        enum CodingKeys: String, CodingKey {
            case browserDownloadURL = "browser_download_url"
        }
    }
}
