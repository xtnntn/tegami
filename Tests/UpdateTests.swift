import Foundation

@main
struct UpdateTests {
  static func main() async throws {
    let base = "https://github.com/xtnntn/tegami/releases"
    func check(_ current: String, tag: String = "v0.4.10", code: Int = 200) async throws -> UpdateCheck {
      try await UpdateCheck.check(current: current) { url in
        let isTag = url.absoluteString == base + "/latest"
        if !isTag {
          precondition(url.absoluteString == base + "/download/v0.4.10/Tegami-0.4.10-macOS-arm64.dmg")
        }
        let target = isTag ? base + "/tag/" + tag : "https://release-assets.githubusercontent.com/file"
        return HTTPURLResponse(url: URL(string: target)!, statusCode: isTag ? 200 : code,
          httpVersion: nil, headerFields: nil)!
      }
    }
    let available = try await check("0.4.9")
    let ahead = try await check("0.5.0")
    let current = try await check("0.4.10")
    let pending = try await check("0.4.9", code: 404)
    precondition(available.download?.pathExtension == "dmg")
    precondition(ahead.status == "ahead" && ahead.download == nil)
    precondition(current.status == "current" && current.download == nil)
    precondition(pending.status == "pending" && pending.download == nil)
    for tag in ["v0.4.11-rc1", "v0.4", "v01.0.0", "v1.2.3?next=other", "v1.2.3/other"] {
      do {
        _ = try await check("0.4.9", tag: tag)
        fatalError("Accepted invalid release")
      } catch URLError.badServerResponse {}
    }
    print("PASS Mac update versions, asset, missing package, invalid tags")
  }
}
