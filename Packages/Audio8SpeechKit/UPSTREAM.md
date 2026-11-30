# Audio8 SDK source provenance

Runtime source is copied without changes from the official Apache-2.0 version:
https://huggingface.co/Edge0/Audio8-ASR-0.1B-iOS-ANE/tree/4b9f5164d917221dd28af4b858cd4feb02ca3607/SpeechKit

The eight runtime Swift files are byte-identical to that revision. `Package.swift`
is modified to link the local compatibility package and omit demo/CLI targets.
The historical Apache-2.0 grant is retained in `LICENSE` and
`../../licenses/Audio8-SDK-Apache-2.0.txt`. This does not describe the license of
the repository's current HEAD, which subsequently changed to CC BY-NC 4.0.

No model weights or tokenizer files are included here. Model assets are prepared
separately under their own CC BY-NC 4.0 terms; see `../../docs/model-licenses.md`.
