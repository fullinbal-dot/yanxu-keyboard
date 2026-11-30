// Experimental Swift adapter for the API surface used by the Audio8 SDK.
// Native execution remains Microsoft ONNX Runtime 1.24.2 (Vendor/LICENSE).
import Foundation
import CORTTrial

public enum ORTLoggingLevel: Int32 { case verbose = 0, info = 1, warning = 2, error = 3, fatal = 4 }
public enum ORTTensorElementDataType: Int32 { case undefined = 0, float = 1, uint8 = 2, int8 = 3, uint16 = 4, int16 = 5, int32 = 6, int64 = 7, string = 8, bool = 9, float16 = 10, double = 11, uint32 = 12, uint64 = 13, bfloat16 = 16 }
public struct ORTTrialError: Error, CustomStringConvertible { public let description: String }
private func checked(_ operation: (UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>) -> Int32) throws {
    var error: UnsafeMutablePointer<CChar>?
    let status = operation(&error)
    defer { if let error { aort_free(error) } }
    if status != 0 { throw ORTTrialError(description: error.map { String(cString: $0) } ?? "ONNX Runtime adapter error") }
}
public final class ORTEnv {
    fileprivate let handle: UnsafeMutableRawPointer
    public static var runtimeVersion: String { String(cString: aort_version()) }
    public init(loggingLevel: ORTLoggingLevel) throws {
        var out: UnsafeMutableRawPointer?
        try checked { aort_env_create(loggingLevel.rawValue, &out, $0) }
        handle = out!
    }
    deinit { aort_env_release(handle) }
}
public final class ORTSessionOptions {
    fileprivate let handle: UnsafeMutableRawPointer
    public init() throws {
        var out: UnsafeMutableRawPointer?
        try checked { aort_options_create(&out, $0) }
        handle = out!
    }
    public func setIntraOpNumThreads(_ threads: Int32) throws { try checked { aort_options_threads(handle, threads, $0) } }
    deinit { aort_options_release(handle) }
}
public final class ORTRunOptions {}
public struct ORTTensorTypeAndShapeInfo {
    public let shape: [NSNumber]
    public let elementType: ORTTensorElementDataType
    public let elementCount: Int
}
public final class ORTValue {
    fileprivate let handle: UnsafeMutableRawPointer
    // Holding the original NSMutableData is essential: the SDK mutates its KV cache in place.
    private let backingData: NSMutableData?
    public init(tensorData: NSMutableData, elementType: ORTTensorElementDataType, shape: [NSNumber]) throws {
        var out: UnsafeMutableRawPointer?
        let dimensions = shape.map { $0.int64Value }
        try dimensions.withUnsafeBufferPointer { dims in
            try checked { aort_tensor_create(tensorData.mutableBytes, tensorData.length, elementType.rawValue, dims.baseAddress, dims.count, &out, $0) }
        }
        handle = out!; backingData = tensorData
    }
    fileprivate init(adopting handle: UnsafeMutableRawPointer) { self.handle = handle; backingData = nil }
    public func tensorTypeAndShapeInfo() throws -> ORTTensorTypeAndShapeInfo {
        var type: Int32 = 0; var dimensions: UnsafeMutablePointer<Int64>?; var rank = 0; var count = 0
        try checked { aort_tensor_info(handle, &type, &dimensions, &rank, &count, $0) }
        defer { aort_free(dimensions) }
        let shape = dimensions.map { Array(UnsafeBufferPointer(start: $0, count: rank)).map { NSNumber(value: $0) } } ?? []
        return ORTTensorTypeAndShapeInfo(shape: shape, elementType: ORTTensorElementDataType(rawValue: type) ?? .undefined, elementCount: count)
    }
    public func tensorData() throws -> NSMutableData {
        var ptr: UnsafeMutableRawPointer?; var bytes = 0
        try checked { aort_tensor_data(handle, &ptr, &bytes, $0) }
        return NSMutableData(bytes: ptr, length: bytes)
    }
    deinit { aort_value_release(handle) }
}
public final class ORTSession {
    fileprivate let handle: UnsafeMutableRawPointer
    private let env: ORTEnv
    public init(env: ORTEnv, modelPath: String, sessionOptions: ORTSessionOptions) throws {
        var out: UnsafeMutableRawPointer?
        try modelPath.withCString { path in try checked { aort_session_create(env.handle, path, sessionOptions.handle, &out, $0) } }
        handle = out!; self.env = env
    }
    public func outputNames() throws -> [String] {
        var count = 0
        try checked { aort_session_output_count(handle, &count, $0) }
        return try (0..<count).map { index in
            var name: UnsafeMutablePointer<CChar>?
            try checked { aort_session_output_name(handle, index, &name, $0) }
            defer { aort_free(name) }
            return String(cString: name!)
        }
    }
    public func run(withInputs inputs: [String: ORTValue], outputNames: Set<String>, runOptions: ORTRunOptions?) throws -> [String: ORTValue] {
        let inNames = Array(inputs.keys); let outNames = Array(outputNames)
        let cInNames = inNames.map { strdup($0)! }; let cOutNames = outNames.map { strdup($0)! }
        defer { cInNames.forEach { free($0) }; cOutNames.forEach { free($0) } }
        let inPointers = cInNames.map { Optional(UnsafePointer($0)) }; let outPointers = cOutNames.map { Optional(UnsafePointer($0)) }
        let values = inNames.map { Optional(inputs[$0]!.handle) }
        var result = [UnsafeMutableRawPointer?](repeating: nil, count: outNames.count)
        try inPointers.withUnsafeBufferPointer { names in
            try outPointers.withUnsafeBufferPointer { requested in
                try values.withUnsafeBufferPointer { feeds in
                    try result.withUnsafeMutableBufferPointer { outputs in
                        try checked { aort_session_run(handle, names.baseAddress, feeds.baseAddress, feeds.count, requested.baseAddress, requested.count, outputs.baseAddress, $0) }
                    }
                }
            }
        }
        return Dictionary(uniqueKeysWithValues: zip(outNames, result).map { ($0, ORTValue(adopting: $1!)) })
    }
    deinit { aort_session_release(handle) }
}
