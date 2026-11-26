#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
validation_build="$(mktemp -d "${TMPDIR:-/tmp}/logos-dictation-core.XXXXXX")"
trap 'rm -rf "$validation_build"' EXIT
swiftc_path="$(xcrun --find swiftc)"
plugin_library="$(dirname "$(dirname "$swiftc_path")")/lib/swift/host/plugins/testing/libTestingMacros.dylib"
plugin_flags=()
if [[ -f "$plugin_library" ]]; then
  plugin_flags=(-Xswiftc -load-plugin-library -Xswiftc "$plugin_library")
fi
CLANG_MODULE_CACHE_PATH="$project_root/Validation/.build/ModuleCache" \
SWIFTPM_MODULECACHE_OVERRIDE="$project_root/Validation/.build/ModuleCache" \
xcrun swift test --package-path "$project_root/Validation" --disable-sandbox \
  --scratch-path "$validation_build" \
  --cache-path "$project_root/Validation/.build/cache" \
  --config-path "$project_root/Validation/.build/config" \
  --security-path "$project_root/Validation/.build/security" \
  "${plugin_flags[@]}"
