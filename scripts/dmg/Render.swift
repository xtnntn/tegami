import AppKit
import WebKit

// Render once per scale in the system WebKit. No screen, network or user profile required.
@main @MainActor
final class Postcard: NSObject, WKNavigationDelegate {
  let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
  let version = CommandLine.arguments[2]
  let web: WKWebView

  static func main() {
    NSApplication.shared.setActivationPolicy(.prohibited)
    let renderer = Postcard()
    renderer.web.navigationDelegate = renderer
    renderer.web.loadFileURL(
      renderer.folder.appendingPathComponent("card.html"), allowingReadAccessTo: renderer.folder)
    withExtendedLifetime(renderer) { NSApp.run() }
  }

  override init() {
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    web = WKWebView(frame: .zero, configuration: config)
    super.init()
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    Task {
      do {
        let art = try Data(contentsOf: folder.appendingPathComponent("coast.png")).base64EncodedString()
        for scale in [1, 2] {
          let result: Any? = try await withCheckedThrowingContinuation { continuation in
            web.callAsyncJavaScript(
              "return await postcard(scale, version, art)",
              arguments: ["scale": scale, "version": version, "art": art],
              in: nil, in: .page) { continuation.resume(with: $0) }
          }
          guard let png = result as? String, let data = Data(base64Encoded: png) else {
            throw CocoaError(.fileReadCorruptFile)
          }
          let file = scale == 1 ? "card.png" : "card@2x.png"
          try data.write(to: folder.appendingPathComponent(file))
        }
        exit(0)
      } catch {
        print("Unable to render the installation card", String(describing: error).prefix(512))
        exit(1)
      }
    }
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
               withError error: Error) {
    print(error)
    exit(1)
  }
}
