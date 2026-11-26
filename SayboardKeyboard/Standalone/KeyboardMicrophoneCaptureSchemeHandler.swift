import Foundation
import WebKit

// Local-scheme approach adapted from KeyVox (MIT), Copyright (c) 2026 Dominic Esposito.
// See ThirdPartyNotices/KeyVox-LICENSE.md; source revision 44da3705fc3fc44b0c0213d4a819df77963e3757.
/// Serves one bundled document; no HTTP requests or remote scripts are involved.
final class KeyboardMicrophoneCaptureSchemeHandler: NSObject, WKURLSchemeHandler {
  static let scheme = "logos-microphone"
  static let pageURL = URL(string: "logos-microphone://keyboard/MicrophoneCapture.html")!

  func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
    guard let url = urlSchemeTask.request.url,
          url == Self.pageURL,
          let file = Bundle.main.url(forResource: "MicrophoneCapture", withExtension: "html"),
          let data = try? Data(contentsOf: file),
          let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1",
            headerFields: ["Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store",
              "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp",
              "Cross-Origin-Resource-Policy": "same-origin"]) else {
      urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
      return
    }
    urlSchemeTask.didReceive(response)
    urlSchemeTask.didReceive(data)
    urlSchemeTask.didFinish()
  }

  func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}
}
