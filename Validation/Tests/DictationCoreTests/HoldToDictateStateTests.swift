import Foundation
import Testing
@testable import DictationCore

@Suite("Hold gesture lifecycle")
struct HoldToDictateStateTests {
  @Test func releaseBeforeRecorderStartsStillStopsAndBlocksAnotherPress() {
    var state = HoldToDictateState()
    let id = UUID()
    #expect(state.begin(id: id) == .start(id))
    #expect(state.release() == .stop(id))
    #expect(state.recorderStarted(id: id) == .stop(id))
    #expect(state.begin() == nil)
    state.complete(id: id)
    #expect(state.phase == .idle)
  }

  @Test func duplicateGesturesAndStaleCompletionCannotAffectCurrentPress() {
    var state = HoldToDictateState()
    let id = UUID()
    _ = state.begin(id: id)
    #expect(state.begin() == nil)
    _ = state.recorderStarted(id: id)
    state.complete(id: UUID())
    #expect(state.phase == .recording(id))
    #expect(state.release(cancelled: true) == .cancel(id))
    #expect(state.release() == nil)
    #expect(state.release(cancelled: true) == .cancel(id))
    state.complete(id: id)
    #expect(state.begin() != nil)
  }

  @Test func leavingEditorAfterReleaseCanStillCancelPendingTranscription() {
    var state = HoldToDictateState()
    let id = UUID()
    _ = state.begin(id: id)
    _ = state.recorderStarted(id: id)
    _ = state.release()
    #expect(state.release(cancelled: true) == .cancel(id))
    #expect(state.currentID == id)
    #expect(!state.isPressed)
    state.complete(id: id)
    #expect(state.currentID == nil)
    #expect(state.begin() != nil)
  }

  @Test func oldRecorderAcknowledgementDoesNotChangeNewRequest() {
    var state = HoldToDictateState()
    let id = UUID()
    _ = state.begin(id: id)
    #expect(state.recorderStarted(id: UUID()) == nil)
    #expect(state.phase == .starting(id))
    _ = state.recorderStarted(id: id)
    #expect(state.phase == .recording(id))
    #expect(state.release() == .stop(id))
  }
}
