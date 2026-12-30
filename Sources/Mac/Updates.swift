import Foundation

struct UpdateCheck: Encodable {
  let current: String
  let latest: String
  let status: String

  private static let releases = "https://github.com/xtnntn/tegami/releases"
  private var installer: URL {
    URL(string: "\(Self.releases)/download/v\(latest)/Tegami-\(latest)-macOS-arm64.dmg")!
  }
  var download: URL? { status == "available" ? installer : nil }

  // GitHub's latest redirect works even when the shared anonymous API quota is exhausted.
  static func check(current: String, head: (URL) async throws -> HTTPURLResponse = request)
    async throws -> UpdateCheck
  {
    let response = try await head(URL(string: releases + "/latest")!)
    let latest = String((response.url?.lastPathComponent ?? "").dropFirst())
    let version = #"^(0|[1-9][0-9]{0,8})(\.(0|[1-9][0-9]{0,8})){2}$"#
    guard response.statusCode == 200,
      response.url?.absoluteString == releases + "/tag/v" + latest,
      [current, latest].allSatisfy({ $0.range(of: version, options: .regularExpression) != nil })
    else { throw URLError(.badServerResponse) }

    func result(_ status: String) -> UpdateCheck {
      UpdateCheck(current: current, latest: latest, status: status)
    }
    switch current.compare(latest, options: .numeric) {
    case .orderedSame: return result("current")
    case .orderedDescending: return result("ahead")
    case .orderedAscending:
      let update = result("available")
      let asset = try await head(update.installer)
      if asset.statusCode == 404 { return result("pending") }
      guard asset.statusCode == 200, asset.url?.scheme == "https",
        asset.url?.host == "release-assets.githubusercontent.com"
      else { throw URLError(.badServerResponse) }
      return update
    }
  }

  private static func request(_ url: URL) async throws -> HTTPURLResponse {
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForResource = 12
    let session = URLSession(configuration: config)
    defer { session.finishTasksAndInvalidate() }
    var request = URLRequest(url: url)
    request.httpMethod = "HEAD"
    let (_, response) = try await session.data(for: request)
    guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
    return http
  }
}
