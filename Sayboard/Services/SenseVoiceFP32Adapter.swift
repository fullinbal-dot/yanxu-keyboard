// Adapted from FluidInference/FluidAudio v0.15.5 SenseVoiceManager.swift.
// SPDX-License-Identifier: Apache-2.0
// Changes: use the pinned FP32 export's fixed 1800-frame input, preserve true
// speech_lengths, validate shapes, honor tensor strides and support cancellation.
// Upstream license: https://github.com/FluidInference/FluidAudio/blob/v0.15.5/LICENSE

import CoreML
@preconcurrency import FluidAudio
import Foundation

/// Local inference only. Models are supplied by the existing CPUOnly loader.
actor SenseVoiceFP32Adapter {
  private let models: SenseVoiceModels

  init(models: SenseVoiceModels) {
    self.models = models
  }

  func transcribe(audio: [Float]) throws -> String {
    try Task.checkCancellation()
    let inputSampleCount = audio.count
    let audio = try SenseVoiceFP32Contract.prepareAudio(audio)
    let preprocessorStarted = ContinuousClock.now
    DiagnosticLog.write("sensevoice-fp32: preprocessor start inputSamples=\(inputSampleCount) modelSamples=\(audio.count)")
    let waveform = try MLMultiArray(shape: [1, NSNumber(value: audio.count)], dataType: .float32)
    let waveformPointer = waveform.dataPointer.assumingMemoryBound(to: Float.self)
    for index in audio.indices {
      waveformPointer[index] = audio[index] * SenseVoiceFP32Contract.waveformScale
    }
    let waveformInput = try MLDictionaryFeatureProvider(dictionary: [
      "waveform": MLFeatureValue(multiArray: waveform),
    ])
    let preprocessed = try self.models.preprocessor.prediction(from: waveformInput)
    guard let features = preprocessed.featureValue(for: "features")?.multiArrayValue,
          features.dataType == .float32, features.shape.count == 3,
          features.shape[0].intValue == 1,
          features.shape[2].intValue == SenseVoiceFP32Contract.featureDimension
    else { throw SenseVoiceFP32Error.invalidFeatureShape }
    let plan = try SenseVoiceFP32Contract.FramePlan(featureFrames: features.shape[1].intValue)
    DiagnosticLog.write(
      "sensevoice-fp32: preprocessor complete featureFrames=\(plan.featureFrames) "
        + "elapsed=\(preprocessorStarted.duration(to: .now))"
    )
    let featurePointer = features.dataPointer.assumingMemoryBound(to: Float.self)
    let frameStride = features.strides[1].intValue
    let featureStride = features.strides[2].intValue
    let padded = try SenseVoiceFP32Contract.paddedFeatures(plan: plan) { frame, dimension in
      featurePointer[frame * frameStride + dimension * featureStride]
    }
    let speech = try MLMultiArray(shape: plan.speechShape.map { NSNumber(value: $0) }, dataType: .float32)
    let speechPointer = speech.dataPointer.assumingMemoryBound(to: Float.self)
    padded.withUnsafeBufferPointer { source in
      speechPointer.update(from: source.baseAddress!, count: source.count)
    }
    let speechLengths = try Self.control(plan.speechLength)
    let language = try Self.control(SenseVoiceFP32Contract.language)
    let textNorm = try Self.control(SenseVoiceFP32Contract.textNorm)
    let encoderInput = try MLDictionaryFeatureProvider(dictionary: [
      "speech": MLFeatureValue(multiArray: speech),
      "speech_lengths": MLFeatureValue(multiArray: speechLengths),
      "language": MLFeatureValue(multiArray: language),
      "textnorm": MLFeatureValue(multiArray: textNorm),
    ])
    try Task.checkCancellation()
    let encoderStarted = ContinuousClock.now
    DiagnosticLog.write("sensevoice-fp32: encoder start shape=[1,1800,560] speechLength=\(plan.speechLength)")
    let encoded = try self.models.encoder.prediction(from: encoderInput)
    try Task.checkCancellation()
    guard let logits = encoded.featureValue(for: "ctc_logits")?.multiArrayValue,
          logits.dataType == .float32, logits.shape.count == 3,
          logits.shape[0].intValue == 1,
          logits.shape[2].intValue == self.models.vocabulary.count
    else { throw SenseVoiceFP32Error.invalidLogitShape }
    DiagnosticLog.write(
      "sensevoice-fp32: encoder complete logitFrames=\(logits.shape[1].intValue) "
        + "elapsed=\(encoderStarted.duration(to: .now))"
    )
    let decoderStarted = ContinuousClock.now
    let logitPointer = logits.dataPointer.assumingMemoryBound(to: Float.self)
    let logitFrameStride = logits.strides[1].intValue
    let tokenStride = logits.strides[2].intValue
    let ids = try SenseVoiceFP32Contract.greedyTokenIDs(
      availableFrames: logits.shape[1].intValue, vocabularySize: logits.shape[2].intValue,
      validFrames: plan.validLogitFrames
    ) { frame, token in
      logitPointer[frame * logitFrameStride + token * tokenStride]
    }
    // Reuse FluidAudio's public SentencePiece detokenizer. Same metadata-tag
    // removal as its SenseVoiceManager; no audio or transcript logging here.
    let transcript = SenseVoiceFP32Contract.cleanTranscript(decodeCtcTokenIds(ids, vocabulary: self.models.vocabulary))
    DiagnosticLog.write(
      "sensevoice-fp32: decode complete validFrames=\(plan.validLogitFrames) "
        + "elapsed=\(decoderStarted.duration(to: .now))"
    )
    return transcript
  }

  private static func control(_ value: Int32) throws -> MLMultiArray {
    let tensor = try MLMultiArray(shape: [1], dataType: .int32)
    tensor[0] = NSNumber(value: value)
    return tensor
  }
}
