import Foundation

/// A press owns one request until its transcription pipeline finishes.
/// Releasing before the recorder acknowledges start still sends a stop.
struct HoldToDictateState {
  enum Phase: Equatable {
    case idle
    case starting(UUID)
    case recording(UUID)
    case finishing(UUID)
  }

  enum Effect: Equatable {
    case start(UUID)
    case stop(UUID)
    case cancel(UUID)
  }

  private(set) var phase: Phase = .idle

  var currentID: UUID? {
    switch self.phase {
    case .idle: nil
    case .starting(let id), .recording(let id), .finishing(let id): id
    }
  }

  var isPressed: Bool {
    switch self.phase {
    case .starting, .recording: true
    case .idle, .finishing: false
    }
  }

  mutating func begin(id: UUID = UUID()) -> Effect? {
    guard self.phase == .idle else { return nil }
    self.phase = .starting(id)
    return .start(id)
  }

  mutating func release(cancelled: Bool = false) -> Effect? {
    switch self.phase {
    case .starting(let id), .recording(let id):
      self.phase = .finishing(id)
      return cancelled ? .cancel(id) : .stop(id)
    case .finishing(let id) where cancelled:
      return .cancel(id)
    case .idle, .finishing:
      return nil
    }
  }

  mutating func recorderStarted(id: UUID) -> Effect? {
    switch self.phase {
    case .starting(id):
      self.phase = .recording(id)
      return nil
    case .finishing(id):
      return .stop(id)
    default:
      return nil
    }
  }

  mutating func complete(id: UUID) {
    switch self.phase {
    case .starting(id), .recording(id), .finishing(id): self.phase = .idle
    default: break
    }
  }
}
