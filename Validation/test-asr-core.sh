#!/bin/bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
validation_root="$(mktemp -d "${TMPDIR:-/tmp}/logos-asr-core.XXXXXX")"
trap 'rm -rf "$validation_root"' EXIT

python3 - "$project_root" "$validation_root" <<'PY'
from pathlib import Path
import shutil
import sys

project, root = map(Path, sys.argv[1:])
tests = root / 'Tests' / 'SenseVoiceCoreTests'
tests.mkdir(parents=True)
(root / 'Package.swift').write_text('''// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "SenseVoiceCoreValidation", platforms: [.macOS(.v14)],
  targets: [.testTarget(name: "SenseVoiceCoreTests")])
''')
paths = [
    'SayboardInference/Audio8AudioChunks.swift',
    'SayboardTests/Audio8AudioChunksTests.swift',
    'Shared/ModelVariant.swift',
    'Shared/SpeechModelRecommendation.swift',
    'Shared/SpeechLanguages.swift',
    'Shared/OperatingSystem.swift',
    'Sayboard/Services/SenseVoiceArtifacts.swift',
    'Sayboard/Services/SenseVoiceAudioChunks.swift',
    'Sayboard/Services/SenseVoiceFP32Contract.swift',
    'SayboardTests/SenseVoiceTests.swift',
    'SayboardTests/SenseVoiceFP32ContractTests.swift',
    'SayboardTests/SpeechModelRecommendationTests.swift',
    'SayboardTests/ModelVariantRankingTests.swift',
    'SayboardTests/ModelVariantCapabilityTests.swift',
    'SayboardTests/ModelVariantNeuralEngineTests.swift',
]
for path in paths:
    shutil.copy2(project / path, tests / Path(path).name)
print(f'ASR core validation directory: {root}', flush=True)
PY

# CLT SwiftPM may omit its bundled Testing macro plugin. Resolve the plugin
# relative to the selected compiler, and keep all build caches in this run.
swiftc_path="$(xcrun --find swiftc)"
plugin_library="$(dirname "$(dirname "$swiftc_path")")/lib/swift/host/plugins/testing/libTestingMacros.dylib"
plugin_flags=()
if [[ -f "$plugin_library" ]]; then
  plugin_flags=(-Xswiftc -load-plugin-library -Xswiftc "$plugin_library")
fi

CLANG_MODULE_CACHE_PATH="$validation_root/modules" \
SWIFTPM_MODULECACHE_OVERRIDE="$validation_root/modules" \
xcrun swift test --package-path "$validation_root" \
  --scratch-path "$validation_root/build" --cache-path "$validation_root/cache" \
  --config-path "$validation_root/config" --security-path "$validation_root/security" \
  --manifest-cache none --disable-sandbox \
  -Xswiftc -module-cache-path -Xswiftc "$validation_root/modules" \
  "${plugin_flags[@]}"
