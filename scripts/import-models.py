#!/usr/bin/env python3
"""Explicitly copy prepared weights to the app and its AU shared container."""
import argparse
import importlib.util
import json
from pathlib import Path
import shlex
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[1]
spec = importlib.util.spec_from_file_location("model_preparation", ROOT / "scripts/prepare-models.py")
preparation = importlib.util.module_from_spec(spec)
spec.loader.exec_module(preparation)


def run(command, dry_run):
    print(shlex.join(command), flush=True)
    if not dry_run:
        subprocess.run(command, check=True)


def verify_device_files(device, domain, identifier, destination, model):
    with tempfile.TemporaryDirectory(prefix="yanxu-model-file-list-") as temporary:
        inventory = Path(temporary) / "inventory.json"
        command = ["xcrun", "devicectl", "device", "info", "files", "--device", device,
                   "--domain-type", domain, "--domain-identifier", identifier,
                   "--subdirectory", destination, "--recurse",
                   "--json-output", str(inventory), "--quiet"]
        subprocess.run(command, check=True)
        data = json.loads(inventory.read_text())
    actual = {item["relativePath"]: item for item in data["result"]["files"]}
    for artifact in model["files"]:
        item = actual.get(artifact["path"])
        if not item or item["metadata"]["size"] != artifact["bytes"] or not item["resources"].get("isReadable"):
            raise ValueError("Device file missing, unreadable or wrong size: " + destination + "/" + artifact["path"])
    print("Device file inventory verified: " + destination)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--device", required=True, help="Your paired device ID from xcrun devicectl list devices")
    parser.add_argument("--bundle-id", required=True, help="Your main app bundle ID, matching Config/Local.xcconfig")
    parser.add_argument("--app-group", required=True, help="Your App Group, matching Config/Local.xcconfig")
    parser.add_argument("--source", type=Path, default=ROOT / ".models", help="Prepared model root (default: .models)")
    parser.add_argument("--models", nargs="+", help="Model IDs; defaults to SenseVoice FP32 and Qwen 0.8B")
    parser.add_argument("--dry-run", action="store_true", help="Print copy commands without reading weights or contacting the device")
    args = parser.parse_args()
    manifest = json.loads((ROOT / "models/manifest.json").read_text())
    models = preparation.selected_models(manifest, args.models)
    for model in models:
        local = args.source.resolve() / model["id"]
        if not args.dry_run:
            for artifact in model["files"]:
                preparation.verify(local / artifact["path"], artifact)
        private = "Library/Application Support/" + model["stagingPath"]
        shared = "Library/Application Support/StandaloneModels/" + model["id"]
        for domain, identifier, destination in [
            ("appDataContainer", args.bundle_id, private),
            ("appGroupDataContainer", args.app_group, shared),
        ]:
            run(["xcrun", "devicectl", "device", "copy", "to", "--device", args.device,
                 "--source", str(local), "--destination", destination,
                 "--domain-type", domain, "--domain-identifier", identifier], args.dry_run)
            if not args.dry_run:
                verify_device_files(args.device, domain, identifier, destination, model)
    if not args.dry_run:
        print("Transfer and file inventory completed. Reopen the app, select SenseVoice FP32 and Qwen 0.8B, then try dictation.")
        print("File transfer does not by itself prove inference success. No history or audio was read.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        print("Model import failed: " + str(error), file=sys.stderr)
        sys.exit(1)
