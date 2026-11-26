import AVFoundation
import AudioToolbox

/// Explicit development diagnostics; a normal launch does not start an AU or microphone.
enum StandaloneInferenceProbe {
  static func run() {
    #if DEBUG
    let arguments = ProcessInfo.processInfo.arguments
    if arguments.contains("--logos-use-qwen08") {
      let settings = SharedSettings()
      settings.selectedLLMVariant = .qwen35Small
      settings.synchronize()
      DiagnosticLog.write("standalone/maintenance: selected local qwen35-0.8b-q4km")
    }
    guard arguments.contains("--logos-check-inference") else { return }
    DispatchQueue.global(qos: .utility).async {
      let description = StandaloneContract.componentDescription
      let count = AVAudioUnitComponentManager.shared().components(matching: description).count
      DiagnosticLog.write("standalone/probe: matching_components=\(count)")
      AVAudioUnit.instantiate(with: description, options: [.loadOutOfProcess]) { unit, error in
        guard let unit else {
          DiagnosticLog.write("standalone/probe: instantiate_failed code=\((error as NSError?)?.code ?? 0)")
          return
        }
        withExtendedLifetime(unit) {
          let channel = unit.auAudioUnit.messageChannel(for: StandaloneContract.channelName)
          let reply = channel.callAudioUnit?(["command": "ping"])
          DiagnosticLog.write("standalone/probe: ping_phase=\(reply?["phase"] as? String ?? "missing")")
        }
      }
    }
    #endif
  }
}
