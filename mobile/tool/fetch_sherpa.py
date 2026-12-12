#!/usr/bin/env python3
"""Fetch the sherpa-onnx Android AAR and the offline Mandarin ASR model at build time.

Usage:
    python3 mobile/tool/fetch_sherpa.py [--force]

Outputs (gitignored):
- mobile/android/app/libs/sherpa-onnx.aar
- mobile/android/asr_pack/src/main/assets/sherpa/asr/ (encoder, decoder, joiner, tokens.txt: plain files)

The model folder is used two ways (mobile/android/app/build.gradle.kts):
- Play bundle (XC_PLAY=1): it is the on-demand asset pack `asr_pack`. Play downloads it the first time a
  speaking screen opens, and the app reads the files straight from where Play put them.
- The APK shared outside Play: the same folder is added to the app's own assets, so the APK stays one file
  that works offline. The app reads the model from the APK itself, with no copy on disk.
"""

import argparse
import hashlib
import os
import shutil
import sys
import tarfile
import tempfile
import time
import urllib.request
from pathlib import Path

SHERPA_VERSION = "2.0.3"
AAR_URL = f"https://github.com/k2-fsa/sherpa-onnx/releases/download/v{SHERPA_VERSION}/sherpa-onnx-{SHERPA_VERSION}.aar"
ASR_URL = (
    "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/"
    "sherpa-onnx-streaming-zipformer-multi-zh-hans-int8-2023-12-13.tar.bz2"
)

# SHA-256 of the pinned downloads and of the model files taken out of the archive (v2.0.8, audit finding 7). They
# were computed on 12 Dec 2026 from the files the URLs above served then. A download, or a file restored from the
# CI cache, that does not match stops the build: a release replaced at its source would otherwise go into the APK
# unnoticed. When SHERPA_VERSION or ASR_URL changes on purpose, put the new hashes here.
AAR_SHA256 = "4c766e2e74c9d33d595338c21fe3b305c73ba45d47e96a235675c33142a2ec50"
ASR_ARCHIVE_SHA256 = "1a6a02447bc3e7904ff285e40446ca8f368a951f0c64ae435d389a3592faaea1"
ASR_FILE_SHA256 = {
    "encoder-epoch-20-avg-1-chunk-16-left-128.int8.onnx": "d6380c74c75aaf37a739061a9197440fc5ca3f73ee339e588268eff2e9d3bf84",
    "decoder-epoch-20-avg-1-chunk-16-left-128.onnx": "93f0df50c2834fe225bbabd664d59fc2488b15736fbc6acaabddec3188dea9b4",
    "joiner-epoch-20-avg-1-chunk-16-left-128.int8.onnx": "7fa442b8b35b1ab217dbceadb57a7da5388ee445c6c722eab576a57071e0dcea",
    "tokens.txt": "6722bd1585f46f84456b29c3550a343a3cc375b971645773c02ed8e0b4e2405c",
}

MOBILE = Path(__file__).resolve().parent.parent
LIBS_DIR = MOBILE / "android" / "app" / "libs"
AAR_PATH = LIBS_DIR / "sherpa-onnx.aar"
# where builds before v2.0.6 put the model (a .tar.xz the app unpacked on the phone): cleaned up below
OLD_ASSETS_SHERPA = MOBILE / "android" / "app" / "src" / "main" / "assets" / "sherpa"
ASR_DIR = MOBILE / "android" / "asr_pack" / "src" / "main" / "assets" / "sherpa" / "asr"
ROLES = ("encoder", "decoder", "joiner", "tokens")


def download(url: str, dest: Path, retries: int = 3) -> None:
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    for attempt in range(1, retries + 1):
        try:
            print(f"Downloading ({attempt}/{retries}): {url}")
            req = urllib.request.Request(url, headers={"User-Agent": "XueCi-Build/1.0"})
            with urllib.request.urlopen(req, timeout=180) as resp, open(tmp, "wb") as out:
                shutil.copyfileobj(resp, out, length=1024 * 256)
            os.replace(tmp, dest)
            size_mb = dest.stat().st_size / (1024 * 1024)
            print(f"  -> {dest.name} ({size_mb:.1f} MB)")
            return
        except Exception as exc:
            if tmp.exists():
                tmp.unlink(missing_ok=True)
            if attempt == retries:
                raise RuntimeError(f"Failed to download {url}: {exc}") from exc
            time.sleep(3 * attempt)


def sha256(path: Path) -> str:
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1024 * 1024), b""):
            h.update(block)
    return h.hexdigest()


def check_hash(path: Path, expected: str) -> None:
    got = sha256(path)
    if got != expected:
        raise RuntimeError(
            f"SHA-256 mismatch for {path.name}: expected {expected}, got {got}. "
            "The file is not the one that was pinned; the build stops here."
        )


def check_all() -> None:
    """The AAR and the four model files must be exactly the pinned ones (also when they came from a cache)."""
    check_hash(AAR_PATH, AAR_SHA256)
    files = model_files()
    for role in ROLES:
        p = files[role]
        expected = ASR_FILE_SHA256.get(p.name)
        if expected is None:
            raise RuntimeError(f"Unexpected model file {p.name}: no pinned SHA-256 for it.")
        check_hash(p, expected)


def stage_asr(archive: Path, out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    candidates: dict[str, tuple[str, tarfile.TarInfo]] = {}
    with tarfile.open(archive, "r:bz2") as tf:
        for member in tf.getmembers():
            if not member.isfile():
                continue
            name = Path(member.name).name
            if name == "tokens.txt":
                candidates["tokens"] = (name, member)
            else:
                for role in ("encoder", "decoder", "joiner"):
                    if name.startswith(role) and name.endswith(".onnx"):
                        prev = candidates.get(role)
                        if prev is None or (name.endswith(".int8.onnx") and not prev[0].endswith(".int8.onnx")):
                            candidates[role] = (name, member)
        missing = [k for k in ("encoder", "decoder", "joiner", "tokens") if k not in candidates]
        if missing:
            raise RuntimeError(f"Missing required ASR files in archive: {missing}")
        for _, (name, member) in candidates.items():
            src = tf.extractfile(member)
            if src is None:
                continue
            with open(out_dir / name, "wb") as dst:
                shutil.copyfileobj(src, dst)


def cleanup_legacy_assets() -> None:
    """Remove what older builds put in the app's own assets (the .tar.xz pack, retired TTS packs)."""
    if OLD_ASSETS_SHERPA.is_dir():
        shutil.rmtree(OLD_ASSETS_SHERPA)


def model_files() -> dict[str, Path]:
    """The four model files in ASR_DIR by role (int8 preferred), or fewer when some are missing."""
    found: dict[str, Path] = {}
    if not ASR_DIR.is_dir():
        return found
    for p in sorted(ASR_DIR.iterdir()):
        if not p.is_file() or p.stat().st_size == 0:
            continue
        if p.name == "tokens.txt":
            found["tokens"] = p
            continue
        for role in ROLES[:3]:
            if p.name.startswith(role) and p.name.endswith(".onnx"):
                prev = found.get(role)
                if prev is None or (p.name.endswith(".int8.onnx") and not prev.name.endswith(".int8.onnx")):
                    found[role] = p
    return found


def is_ready() -> bool:
    files = model_files()
    return (
        AAR_PATH.is_file()
        and AAR_PATH.stat().st_size > 100_000
        and all(k in files for k in ROLES)
        and files["encoder"].stat().st_size > 1_000_000
        and not OLD_ASSETS_SHERPA.exists()
    )


def describe() -> str:
    files = model_files()
    total = sum(p.stat().st_size for p in files.values()) / (1024 * 1024)
    return ", ".join(f"{p.name} {p.stat().st_size / (1024 * 1024):.1f}M" for p in files.values()) + f" = {total:.1f} MB"


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch the sherpa-onnx Android AAR and the Mandarin ASR model.")
    parser.add_argument("--force", action="store_true", help="Download again even if the files are already there.")
    args = parser.parse_args()

    cleanup_legacy_assets()

    if not args.force and is_ready():
        check_all()
        print("sherpa-onnx AAR + Mandarin ASR model already present (SHA-256 checked):")
        print(f"  AAR: {AAR_PATH.stat().st_size / (1024 * 1024):.1f} MB")
        print(f"  ASR: {describe()}")
        return 0

    with tempfile.TemporaryDirectory(prefix="xueci-sherpa-") as tmp_str:
        tmp = Path(tmp_str)
        if args.force or not AAR_PATH.is_file():
            download(AAR_URL, AAR_PATH)
            try:
                check_hash(AAR_PATH, AAR_SHA256)
            except RuntimeError:
                AAR_PATH.unlink(missing_ok=True)
                raise

        if args.force or not all(k in model_files() for k in ROLES):
            asr_arc = tmp / "sherpa-onnx-streaming-zipformer-multi-zh-hans-int8.tar.bz2"
            download(ASR_URL, asr_arc)
            check_hash(asr_arc, ASR_ARCHIVE_SHA256)
            stage = tmp / "asr_stage"
            stage_asr(asr_arc, stage)
            if ASR_DIR.exists():
                shutil.rmtree(ASR_DIR)
            ASR_DIR.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(stage), str(ASR_DIR))

    if not is_ready():
        raise RuntimeError("Verification failed after fetching the sherpa-onnx AAR and ASR model.")
    check_all()

    print("Ready (SHA-256 checked):")
    print(f"  AAR: {AAR_PATH.stat().st_size / (1024 * 1024):.1f} MB")
    print(f"  ASR: {describe()}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
