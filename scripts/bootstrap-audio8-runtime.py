#!/usr/bin/env python3
"""Prepare the pinned Microsoft ONNX Runtime for local Audio8 builds."""

import argparse
import fcntl
import hashlib
from http.client import HTTPException
from pathlib import Path, PurePosixPath
import shutil
import stat
import sys
import tempfile
from urllib.request import urlopen
from zipfile import BadZipFile, ZipFile


ROOT = Path(__file__).resolve().parents[1]
VENDOR = ROOT / "Packages/onnxruntime-swift-package-manager/Vendor"
CACHE = ROOT / ".models/downloads"
VERSION = "1.24.2"
ARCHIVE_NAME = f"microsoft.ml.onnxruntime.{VERSION}.nupkg"
ARCHIVE_URL = f"https://api.nuget.org/v3-flatcontainer/microsoft.ml.onnxruntime/{VERSION}/{ARCHIVE_NAME}"
ARCHIVE_SHA256 = "782564d3d68e87269ea1812cc94710ad06fe014faf093f01a6f89d0bd58719d3"
HEADERS = "build/native/include"
IOS_ARCHIVE = "runtimes/ios/native/onnxruntime.xcframework.zip"
FRAMEWORK = "ios/onnxruntime.xcframework"
MAC_LIBRARY = "runtimes/osx-arm64/native/libonnxruntime.dylib"
MAC_LINK = f"runtimes/osx-arm64/native/libonnxruntime.{VERSION}.dylib"
NOTICES = ("LICENSE", "ThirdPartyNotices.txt")
BUFFER_SIZE = 1024 * 1024


def archive_matches(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(BUFFER_SIZE), b""):
            digest.update(block)
    return digest.hexdigest() == ARCHIVE_SHA256


def get_archive(source, staging):
    if source is not None:
        if not archive_matches(source):
            raise ValueError(f"SHA-256 mismatch for the supplied ONNX Runtime {VERSION} archive: {source}")
        return source

    cached = CACHE / ARCHIVE_NAME
    if cached.is_file() and archive_matches(cached):
        print(f"Using cached {ARCHIVE_NAME}")
        return cached

    print(f"Downloading {ARCHIVE_URL}", flush=True)
    downloaded = staging / ARCHIVE_NAME
    with urlopen(ARCHIVE_URL, timeout=120) as source_stream, downloaded.open("wb") as output:
        shutil.copyfileobj(source_stream, output, length=BUFFER_SIZE)
    if not archive_matches(downloaded):
        raise ValueError(f"SHA-256 mismatch for the downloaded archive: {ARCHIVE_URL}")
    downloaded.replace(cached)
    return cached


def safe_archive_path(name):
    path = PurePosixPath(name)
    if path.is_absolute() or not path.parts or ".." in path.parts:
        raise ValueError(f"Unsafe ZIP path: {name!r}")
    return path


def extract_file(archive, member, destination):
    destination.parent.mkdir(parents=True, exist_ok=True)
    with archive.open(member) as source, destination.open("xb") as output:
        shutil.copyfileobj(source, output, length=BUFFER_SIZE)


def extract_framework(zipped_framework, ios_directory):
    framework_name = Path(FRAMEWORK).name
    links = []
    with ZipFile(zipped_framework) as archive:
        for info in archive.infolist():
            relative = safe_archive_path(info.filename)
            if relative.parts[0] != framework_name:
                raise ValueError(f"Unexpected XCFramework member: {info.filename}")
            output = ios_directory.joinpath(*relative.parts)
            mode = info.external_attr >> 16
            if info.is_dir():
                output.mkdir(parents=True, exist_ok=True)
            elif stat.S_ISLNK(mode):
                target = archive.read(info).decode("utf-8")
                safe_archive_path(target)
                output.parent.mkdir(parents=True, exist_ok=True)
                links.append((output, target))
            else:
                extract_file(archive, info, output)
                if stat.S_IMODE(mode):
                    output.chmod(stat.S_IMODE(mode) & 0o777)

    framework_directory = ios_directory / framework_name
    for link, target in links:
        link.symlink_to(target)
    for link, _ in links:
        try:
            link.resolve(strict=True).relative_to(framework_directory.resolve())
        except (OSError, RuntimeError, ValueError) as error:
            raise ValueError(f"Invalid XCFramework link: {link.relative_to(ios_directory)}") from error
    if not (framework_directory / "Info.plist").is_file():
        raise ValueError("Missing Info.plist in the ONNX Runtime XCFramework")


def stage_runtime(archive_path, staging):
    staged_vendor = staging / "Vendor"
    framework_zip = staging / "onnxruntime.xcframework.zip"
    with ZipFile(archive_path) as archive:
        headers = [entry for entry in archive.infolist()
                   if entry.filename.startswith(f"{HEADERS}/") and not entry.is_dir()]
        if not headers:
            raise ValueError(f"No ONNX Runtime headers found under {HEADERS}/")
        for entry in headers:
            relative = safe_archive_path(entry.filename)
            extract_file(archive, entry, staged_vendor.joinpath(*relative.parts))
        for member in (MAC_LIBRARY, *NOTICES):
            extract_file(archive, member, staged_vendor / member)
        extract_file(archive, IOS_ARCHIVE, framework_zip)
    extract_framework(framework_zip, (staged_vendor / FRAMEWORK).parent)
    (staged_vendor / MAC_LINK).symlink_to(Path(MAC_LIBRARY).name)
    return staged_vendor


def install_runtime(staged_vendor, backups):
    members = (HEADERS, FRAMEWORK, MAC_LIBRARY, MAC_LINK, *NOTICES)
    installed = []
    try:
        for member in members:
            target = VENDOR / member
            original = backups / member
            staged = staged_vendor / member
            target.parent.mkdir(parents=True, exist_ok=True)
            if target.exists() or target.is_symlink():
                original.parent.mkdir(parents=True, exist_ok=True)
                target.rename(original)
            installed.append((target, original, staged))
            staged.rename(target)
    except BaseException:
        for target, original, staged in reversed(installed):
            if not (staged.exists() or staged.is_symlink()):
                target.rename(staged)
            if original.exists() or original.is_symlink():
                original.rename(target)
        raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--from", dest="source", type=Path, metavar="NUPKG",
                        help="Use an existing Microsoft NuGet archive without network access")
    arguments = parser.parse_args()

    CACHE.mkdir(parents=True, exist_ok=True)
    with (CACHE / f"{ARCHIVE_NAME}.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        with tempfile.TemporaryDirectory(prefix=".audio8-runtime-", dir=CACHE) as temporary:
            staging = Path(temporary)
            archive_path = get_archive(arguments.source, staging)
            staged_vendor = stage_runtime(archive_path, staging)
            install_runtime(staged_vendor, staging / "previous")
    print(f"ONNX Runtime {VERSION} ready in {VENDOR.relative_to(ROOT)}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, BadZipFile, HTTPException, ValueError, KeyError) as error:
        print(f"Audio8 runtime preparation failed: {error}", file=sys.stderr)
        sys.exit(1)
