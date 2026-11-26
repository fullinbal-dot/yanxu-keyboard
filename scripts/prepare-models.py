#!/usr/bin/env python3
"""Prepare pinned local weights on a Mac; never invoked by the iOS app."""
import argparse
import hashlib
import json
from pathlib import Path
import shutil
import sys
import urllib.request
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def digest(path):
    value = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            value.update(block)
    return value.hexdigest()


def verify(path, artifact):
    if not path.is_file() or path.stat().st_size != artifact["bytes"]:
        raise ValueError("Missing file or wrong size: " + str(path))
    if digest(path) != artifact["sha256"]:
        raise ValueError("SHA256 mismatch: " + str(path))


def selected_models(manifest, names):
    names = names or manifest["defaultModels"]
    known = {model["id"]: model for model in manifest["models"]}
    unknown = set(names) - known.keys()
    if unknown:
        raise ValueError("Unknown models: " + ", ".join(sorted(unknown)))
    return [known[name] for name in dict.fromkeys(names)]


def download(url, destination, artifact):
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.exists():
        verify(destination, artifact)
        return
    temporary = destination.with_name(destination.name + ".part")
    print("Downloading " + url, flush=True)
    request = urllib.request.Request(url, headers={"User-Agent": "Yanxu-model-preparation/1"})
    try:
        with urllib.request.urlopen(request, timeout=120) as source, temporary.open("wb") as output:
            shutil.copyfileobj(source, output, length=1024 * 1024)
        verify(temporary, artifact)
        temporary.replace(destination)
    finally:
        if temporary.exists():
            temporary.unlink()


def prepare(model, output, source_root=None, use_download=False, verify_only=False):
    model_root = output / model["id"]
    if verify_only:
        for artifact in model["files"]:
            verify(model_root / artifact["path"], artifact)
        print("Verified " + model["id"])
        return
    if source_root:
        candidates = [source_root / model["stagingPath"], source_root / model["id"]]
        origin = next((path for path in candidates if path.is_dir()), None)
        if origin is None:
            raise ValueError("Model directory not found under --from: " + model["id"])
        for artifact in model["files"]:
            destination = model_root / artifact["path"]
            destination.parent.mkdir(parents=True, exist_ok=True)
            if "generatedContent" in artifact:
                destination.write_bytes(artifact["generatedContent"].encode())
            else:
                original = origin / artifact["path"]
                verify(original, artifact)
                if original.resolve() != destination.resolve():
                    shutil.copy2(original, destination)
            verify(destination, artifact)
    elif use_download:
        if "archive" in model:
            archive = model["archive"]
            archive_path = output / ".downloads" / (model["id"] + ".zip")
            download(archive["url"], archive_path, archive)
            with zipfile.ZipFile(archive_path) as zipped:
                # Read only declared model members, never extract arbitrary archive paths.
                for artifact in model["files"]:
                    destination = model_root / artifact["path"]
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    with zipped.open(artifact["path"]) as source, destination.open("wb") as target:
                        shutil.copyfileobj(source, target, length=1024 * 1024)
                    verify(destination, artifact)
        else:
            for artifact in model["files"]:
                destination = model_root / artifact["path"]
                destination.parent.mkdir(parents=True, exist_ok=True)
                if "generatedContent" in artifact:
                    destination.write_bytes(artifact["generatedContent"].encode())
                    verify(destination, artifact)
                else:
                    download(artifact["url"], destination, artifact)
    print("Prepared " + model["id"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--from", dest="source", type=Path, help="Existing ModelStaging or flat prepared-model directory; no network")
    mode.add_argument("--download", action="store_true", help="Explicitly download pinned sources listed in models/manifest.json")
    mode.add_argument("--verify-only", action="store_true", help="Check prepared files without copying or networking")
    parser.add_argument("--output", type=Path, default=ROOT / ".models", help="Local output directory (default: .models)")
    parser.add_argument("--models", nargs="+", help="Model IDs; defaults to SenseVoice FP32 and Qwen 0.8B")
    args = parser.parse_args()
    manifest = json.loads((ROOT / "models/manifest.json").read_text())
    for model in selected_models(manifest, args.models):
        prepare(model, args.output.resolve(), args.source.resolve() if args.source else None,
                args.download, args.verify_only)
    print("Models ready. Read docs/model-licenses.md before redistributing weights.")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        print("Model preparation failed: " + str(error), file=sys.stderr)
        sys.exit(1)
