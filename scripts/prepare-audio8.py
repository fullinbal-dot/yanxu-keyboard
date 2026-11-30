#!/usr/bin/env python3
"""Prepare the pinned Audio8 model bundle for a local build."""

import argparse
import hashlib
from http.client import HTTPException
import json
from pathlib import Path, PurePosixPath
import sys
import tempfile
from urllib.parse import quote
from urllib.request import urlopen


ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "models/audio8-manifest.json"
DESTINATION = ROOT / "Models/ASRModels.bundle"
LICENSE_URL = "https://creativecommons.org/licenses/by-nc/4.0/"
BUFFER_SIZE = 1024 * 1024


def artifact_matches(path, artifact):
    if not path.is_file() or path.stat().st_size != artifact["size"]:
        return False
    digest = hashlib.sha256()
    with path.open("rb") as source:
        for block in iter(lambda: source.read(BUFFER_SIZE), b""):
            digest.update(block)
    return digest.hexdigest() == artifact["sha256"]


def write_artifact(source, destination, artifact):
    destination.parent.mkdir(parents=True, exist_ok=True)
    digest = hashlib.sha256()
    size = 0
    temporary = None
    try:
        with tempfile.NamedTemporaryFile(mode="wb", prefix=".audio8-", suffix=".part",
                                         dir=destination.parent, delete=False) as output:
            temporary = Path(output.name)
            for block in iter(lambda: source.read(BUFFER_SIZE), b""):
                size += len(block)
                if size > artifact["size"]:
                    raise ValueError(f"Expected {artifact['size']} bytes, received more")
                digest.update(block)
                output.write(block)
        if size != artifact["size"]:
            raise ValueError(f"Expected {artifact['size']} bytes, received {size}")
        if digest.hexdigest() != artifact["sha256"]:
            raise ValueError("SHA-256 does not match models/audio8-manifest.json")
        temporary.chmod(0o644)
        temporary.replace(destination)
    finally:
        if temporary is not None and temporary.exists():
            temporary.unlink()


def prepare_bundle(manifest, local_bundle):
    if local_bundle is not None and not local_bundle.is_dir():
        raise ValueError(f"ASRModels.bundle directory not found: {local_bundle}")

    hub = "https://huggingface.co/" + quote(manifest["repository"])
    revision = quote(manifest["revision"], safe="")
    prefix = quote(manifest["sourcePrefix"])
    print(f"Audio8 model license: {manifest['license']} (attribution, noncommercial use).", flush=True)
    print(f"License: {LICENSE_URL}", flush=True)
    print(f"Official model: {hub}/tree/{revision}/{prefix}", flush=True)

    reused = 0
    for artifact in manifest["files"]:
        relative = PurePosixPath(artifact["path"])
        if relative.is_absolute() or not relative.parts or ".." in relative.parts:
            raise ValueError(f"Invalid path in {MANIFEST.name}: {artifact['path']!r}")
        destination = DESTINATION.joinpath(*relative.parts)
        if artifact_matches(destination, artifact):
            reused += 1
            continue

        try:
            if local_bundle is not None:
                with local_bundle.joinpath(*relative.parts).open("rb") as source:
                    write_artifact(source, destination, artifact)
            else:
                url = f"{hub}/resolve/{revision}/{prefix}/{quote(relative.as_posix())}"
                print(f"Downloading {relative}", flush=True)
                with urlopen(url, timeout=120) as source:
                    write_artifact(source, destination, artifact)
        except (OSError, HTTPException, ValueError) as error:
            raise ValueError(f"{relative}: {error}") from error

    count = len(manifest["files"])
    print(f"Ready: {DESTINATION.relative_to(ROOT)} ({count} verified files, {reused} reused)")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--from", dest="source", type=Path, metavar="BUNDLE",
                      help="Use an existing ASRModels.bundle directory without network access")
    mode.add_argument("--download", action="store_true", help="Fetch the pinned model from Hugging Face")
    arguments = parser.parse_args()
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    prepare_bundle(manifest, arguments.source)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError) as error:
        print(f"Audio8 model preparation failed: {error}", file=sys.stderr)
        sys.exit(1)
