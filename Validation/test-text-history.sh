#!/bin/bash
set -euo pipefail
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
validation_temp="$(mktemp -d "${TMPDIR:-/tmp}/logos-text-history-build.XXXXXX")"
trap 'rm -rf "$validation_temp"' EXIT
xcrun swiftc -swift-version 6 -module-cache-path "$validation_temp/ModuleCache" \
  "$project_root/Shared/HistoryRecord.swift" \
  "$project_root/Shared/TextHistoryPreferences.swift" \
  "$project_root/Shared/HistoryStore.swift" \
  "$project_root/Validation/HistoryValidation/Support.swift" \
  "$project_root/Validation/HistoryValidation/Run.swift" \
  -o "$validation_temp/text-history-validation"
"$validation_temp/text-history-validation"
