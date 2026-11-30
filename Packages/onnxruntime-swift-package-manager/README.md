# ONNX Runtime compatibility package

A small Yanxu-owned C/Swift adapter for the APIs used by the pinned Audio8 SDK.
The adapter source follows this repository's GPL-3.0-or-later license. It is not
Microsoft's complete Objective-C binding and is not a general replacement for it.
Microsoft ONNX Runtime 1.24.2 is downloaded from the official NuGet feed by
`../../scripts/bootstrap-audio8-runtime.py`; binaries and headers under `Vendor`
are ignored. Its MIT license and accompanying third-party notices are preserved
in `../../licenses/ONNXRuntime-LICENSE.txt` and
`../../licenses/ONNXRuntime-ThirdPartyNotices.txt`.

The bridge retains mutable input tensor storage for the SDK's in-place KV cache,
copies returned tensor data for lifetime safety, and supports the nil run-options
path used by this SDK. Other bindings and providers are outside its scope.
