#!/bin/bash
# Runs one module's tests, after checking the module boundaries. Run Scripts/test.sh afterwards
# for the whole suite before calling a fix done (Modules/README.md).
# Usage: Scripts/test-module.sh <Module>
set -euo pipefail
cd "$(dirname "$0")/.."

MODULES="Platform App Clipboard Calendar Media Timer Agent Files Capture Translate Windows SystemEvents Overview Tools Notes"
module="${1:-}"

case "$module" in
    Platform) suites="NotchCoreTests|NotchShellTests" ;;
    Clipboard) suites="ClipboardCoreTests|ClipboardFeatureTests|ClipboardMCPTests" ;;
    Agent) suites="AgentCoreTests|AgentFeatureTests" ;;
    Capture) suites="CaptureCoreTests|CaptureFeatureTests" ;;
    Calendar | Files) suites="${module}CoreTests|${module}FeatureTests" ;;
    Media | Timer | Translate | Windows | SystemEvents) suites="${module}CoreTests" ;;
    Overview) suites="OverviewCoreTests|OverviewFeatureTests" ;;
    Notes) suites="NotesCoreTests|NotesFeatureTests" ;;
    Tools) suites="ToolsFeatureTests" ;;
    App) suites="" ;;
    *)
        echo "Unknown module '$module'. One of: $MODULES" >&2
        exit 2
        ;;
esac

Scripts/check-modules.sh
Scripts/check-module-maps.sh
if [[ -z "$suites" ]]; then
    echo "$module has no tests of its own: build the app and try it by hand, then run Scripts/test.sh."
    exit 0
fi
exec Scripts/test.sh --filter "^($suites)\."
