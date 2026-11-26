import UIKit
import WebKit

// Portions adapted from KeyVox, Copyright (c) 2026 Dominic Esposito (MIT).
// License: ThirdPartyNotices/KeyVox-LICENSE.md. Source revision:
// 44da3705fc3fc44b0c0213d4a819df77963e3757, iOS/KeyVox Keyboard/Core/Dictation/Standalone.
@MainActor
final class KeyboardMicrophoneCapture: NSObject {
  var onStarted: (() -> Void)?
  var onAudio: ((_ samples: Data, _ sampleRate: Double) -> Void)?
  var onStopped: (() -> Void)?
  var onFailure: (() -> Void)?

  private let mount: (UIView) -> Void
  private var webView: WKWebView?
  private var pageReady = false
  private var loading = false
  private var generation = 0
  private var wantsCapture = false
  private var awaitingStop = false
  private var startTime: TimeInterval = 0
  private var sawFirstBuffer = false

  init(mount: @escaping (UIView) -> Void) {
    self.mount = mount
    super.init()
  }

  /// Loads only a bundled page. No microphone or audio context is opened here.
  func prepare() {
    guard !self.pageReady, !self.loading else { return }
    self.loading = true
    let view = self.webView ?? self.makeWebView()
    view.load(URLRequest(url: KeyboardMicrophoneCaptureSchemeHandler.pageURL))
  }

  func start() {
    guard !self.wantsCapture else { return }
    self.generation &+= 1
    self.wantsCapture = true
    self.awaitingStop = false
    self.sawFirstBuffer = false
    self.startTime = ProcessInfo.processInfo.systemUptime
    if self.pageReady {
      self.evaluate("startCapture(\(self.generation))")
    } else {
      self.prepare()
    }
  }

  func stop() {
    self.wantsCapture = false
    self.awaitingStop = true
    if self.pageReady {
      self.evaluate("stopCapture(\(self.generation))")
    } else {
      self.awaitingStop = false
      self.onStopped?()
    }
  }

  /// The caller uses this when a hold is cancelled or the keyboard disappears.
  /// It never reports an insertion-ready recording.
  func cancel() {
    self.wantsCapture = false
    self.awaitingStop = false
    if self.pageReady {
      self.webView?.evaluateJavaScript("cancelCapture(); 0")
    }
    self.generation &+= 1
  }

  func deactivate() {
    self.cancel()
    // Navigating away destroys the old document as well as any pending permission/start.
    if let view = self.webView {
      view.navigationDelegate = nil
      view.uiDelegate = nil
      view.configuration.userContentController.removeScriptMessageHandler(forName: "capture")
      view.stopLoading()
      view.loadHTMLString("<!doctype html><meta charset='utf-8'>", baseURL: nil)
      view.removeFromSuperview()
    }
    self.webView = nil
    self.pageReady = false
    self.loading = false
  }

  private func makeWebView() -> WKWebView {
    let configuration = WKWebViewConfiguration()
    configuration.allowsInlineMediaPlayback = true
    configuration.mediaTypesRequiringUserActionForPlayback = []
    configuration.websiteDataStore = .nonPersistent()
    configuration.setURLSchemeHandler(KeyboardMicrophoneCaptureSchemeHandler(),
      forURLScheme: KeyboardMicrophoneCaptureSchemeHandler.scheme)
    configuration.userContentController.add(KeyboardMicrophoneCaptureRelay(self), name: "capture")
    let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: configuration)
    view.navigationDelegate = self
    view.uiDelegate = self
    view.alpha = 0.02
    view.isUserInteractionEnabled = false
    view.isAccessibilityElement = false
    self.webView = view
    self.mount(view)
    return view
  }

  private func evaluate(_ expression: String) {
    let token = self.generation
    self.webView?.evaluateJavaScript(expression + "; 0") { [weak self] _, error in
      guard let self, token == self.generation, error != nil else { return }
      self.fail()
    }
  }

  private func fail() {
    let shouldReport = self.wantsCapture || self.awaitingStop
    self.wantsCapture = false
    self.awaitingStop = false
    self.webView?.evaluateJavaScript("cancelCapture(); 0")
    DiagnosticLog.write("keyboard/mic: capture failed")
    if shouldReport { self.onFailure?() }
  }

  fileprivate func receive(_ body: Any) {
    guard let message = body as? [String: Any], let type = message["type"] as? String else { return }
    if type == "ready" {
      self.pageReady = true
      self.loading = false
      if self.wantsCapture { self.evaluate("startCapture(\(self.generation))") }
      return
    }
    guard let token = message["id"] as? Int, token == self.generation else { return }
    switch type {
    case "started":
      if self.wantsCapture {
        DiagnosticLog.write("keyboard/mic: opened elapsed_ms=\(Int((ProcessInfo.processInfo.systemUptime - self.startTime) * 1000))")
        self.onStarted?()
      }
    case "audio":
      guard self.wantsCapture || self.awaitingStop,
            let encoded = message["samples"] as? String,
            let data = Data(base64Encoded: encoded),
            let sampleRate = message["sampleRate"] as? Double else { return }
      if !self.sawFirstBuffer {
        self.sawFirstBuffer = true
        DiagnosticLog.write("keyboard/mic: first_buffer elapsed_ms=\(Int((ProcessInfo.processInfo.systemUptime - self.startTime) * 1000)) sample_rate=\(sampleRate)")
      }
      self.onAudio?(data, sampleRate)
    case "stopped":
      guard self.awaitingStop else { return }
      self.awaitingStop = false
      DiagnosticLog.write("keyboard/mic: released")
      self.onStopped?()
    case "interrupted":
      self.wantsCapture = false
      self.awaitingStop = false
      DiagnosticLog.write("keyboard/mic: interrupted and released")
      self.onStopped?()
    case "failed":
      self.fail()
    default:
      break
    }
  }
}

extension KeyboardMicrophoneCapture: WKNavigationDelegate {
  func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
    decisionHandler: @escaping @MainActor (WKNavigationActionPolicy) -> Void) {
    let scheme = navigationAction.request.url?.scheme
    decisionHandler(scheme == KeyboardMicrophoneCaptureSchemeHandler.scheme || scheme == "about" ? .allow : .cancel)
  }

  func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
    self.loading = false
    self.pageReady = false
    self.fail()
  }

  func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
    withError error: any Error) {
    self.loading = false
    self.pageReady = false
    self.fail()
  }

  func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
    self.pageReady = false
    self.loading = false
    self.fail()
  }
}

extension KeyboardMicrophoneCapture: WKUIDelegate {
  func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
    initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
    decisionHandler: @escaping @MainActor (WKPermissionDecision) -> Void) {
    decisionHandler(type == .microphone && self.wantsCapture ? .grant : .deny)
  }
}

@MainActor
private final class KeyboardMicrophoneCaptureRelay: NSObject, WKScriptMessageHandler {
  private weak var owner: KeyboardMicrophoneCapture?

  init(_ owner: KeyboardMicrophoneCapture) { self.owner = owner }

  func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
    self.owner?.receive(message.body)
  }
}
