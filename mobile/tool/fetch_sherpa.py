#!/usr/bin/env python3
"""Fetch sherpa-onnx Android AAR + offline Mandarin TTS & ASR models at build time.

Usage:
    python3 mobile/tool/fetch_sherpa.py [--force]

Downloads (never committed to git; bundled into APK/AAB so runtime is 100% offline):
- sherpa-onnx-2.0.3.aar -> mobile/android/app/libs/sherpa-onnx.aar
- vits-icefall-zh-aishell3.tar.bz2 (Apache-2.0) -> mobile/android/app/src/main/assets/sherpa/tts/
- sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23.tar.bz2 (Apache-2.0, int8)
  -> mobile/android/app/src/main/assets/sherpa/asr/
"""

import argparse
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
TTS_URL = "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-icefall-zh-aishell3.tar.bz2"
ASR_URL = "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-zh-14M-2023-02-23.tar.bz2"

MOBILE = Path(__file__).resolve().parent.parent
LIBS_DIR = MOBILE / "android" / "app" / "libs"
AAR_PATH = LIBS_DIR / "sherpa-onnx.aar"
ASSETS_SHERPA = MOBILE / "android" / "app" / "src" / "main" / "assets" / "sherpa"
TTS_DIR = ASSETS_SHERPA / "tts"
ASR_DIR = ASSETS_SHERPA / "asr"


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


def extract_tts(archive: Path, out_dir: Path) -> None:
    if out_dir.exists():
        shutil.rmtree(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    wanted_names = {"model.onnx", "lexicon.txt", "tokens.txt", "rule.far"}
    with tarfile.open(archive, "r:bz2") as tf:
        for member in tf.getmembers():
            if not member.isfile():
                continue
            name = Path(member.name).name
            if name in wanted_names or name.endswith(".fst"):
                src = tf.extractfile(member)
                if src is None:
                    continue
                with open(out_dir / name, "wb") as dst:
                    shutil.copyfileobj(src, dst)
    required = ["model.onnx", "lexicon.txt", "tokens.txt"]
    missing = [f for f in required if not (out_dir / f).is_file() or (out_dir / f).stat().st_size == 0]
    if missing:
        raise RuntimeError(f"Missing required TTS files in {out_dir}: {missing}")


def extract_asr(archive: Path, out_dir: Path) -> None:
    if out_dir.exists():
        shutil.rmtree(out_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    candidates: dict[str, tuple[str, tarfile.TarInfo]] = {}
    with tarfile.open(archive, "r:bz2") as tf:
        for member in tf.getmembers():
            if not member.isfile():
                continue
            name = Path(member.name).name
            if name == "tokens.txt":
                candidates["tokens"] = (name, member)
            elif name.startswith("encoder") and name.endswith(".int8.onnx"):
                candidates["encoder"] = (name, member)
            elif name.startswith("joiner") and name.endswith(".int8.onnx"):
                candidates["joiner"] = (name, member)
            elif name.startswith("decoder") and name.endswith(".onnx"):
                # Prefer int8 decoder if available, otherwise keep standard decoder (already compact ~2 MB)
                prev = candidates.get("decoder")
                if prev is None or name.endswith(".int8.onnx"):
                    candidates["decoder"] = (name, member)
        missing = [k for k in ("encoder", "decoder", "joiner", "tokens") if k not in candidates]
        if missing:
            raise RuntimeError(f"Missing required ASR files in archive: {missing}")
        for _, (name, member) in candidates.items():
            src = tf.extractfile(member)
            if src is None:
                continue
            with open(out_dir / name, "wb") as dst:
                shutil.copyfileobj(src, dst)


def dir_size_mb(path: Path) -> float:
    return sum(f.stat().st_size for f in path.rglob("*") if f.is_file()) / (1024 * 1024)


def is_ready() -> bool:
    if not AAR_PATH.is_file() or AAR_PATH.stat().st_size < 100_000:
        return False
    tts_ok = all((TTS_DIR / f).is_file() for f in ("model.onnx", "lexicon.txt", "tokens.txt"))
    if not tts_ok:
        return False
    asr_files = {p.name for p in ASR_DIR.glob("*")} if ASR_DIR.is_dir() else set()
    asr_ok = (
        "tokens.txt" in asr_files
        and any(n.startswith("encoder") and n.endswith(".onnx") for n in asr_files)
        and any(n.startswith("decoder") and n.endswith(".onnx") for n in asr_files)
        and any(n.startswith("joiner") and n.endswith(".onnx") for n in asr_files)
    )
    return asr_ok


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch sherpa-onnx Android AAR and Mandarin speech models.")
    parser.add_argument("--force", action="store_true", help="Re-download even if assets already exist.")
    args = parser.parse_args()

    if not args.force and is_ready():
        print("sherpa-onnx AAR + Mandarin TTS/ASR models already present:")
        print(f"  AAR: {AAR_PATH.stat().st_size / (1024 * 1024):.1f} MB")
        print(f"  TTS: {dir_size_mb(TTS_DIR):.1f} MB ({', '.join(sorted(p.name for p in TTS_DIR.iterdir()))})")
        print(f"  ASR: {dir_size_mb(ASR_DIR):.1f} MB ({', '.join(sorted(p.name for p in ASR_DIR.iterdir()))})")
        return 0

    with tempfile.TemporaryDirectory(prefix="xueci-sherpa-") as tmp_str:
        tmp = Path(tmp_str)
        if args.force or not AAR_PATH.is_file():
            download(AAR_URL, AAR_PATH)

        if args.force or not all((TTS_DIR / f).is_file() for f in ("model.onnx", "lexicon.txt", "tokens.txt")):
            tts_arc = tmp / "vits-icefall-zh-aishell3.tar.bz2"
            download(TTS_URL, tts_arc)
            extract_tts(tts_arc, TTS_DIR)

        if args.force or not is_ready():
            asr_arc = tmp / "sherpa-onnx-streaming-zipformer-zh-14M.tar.bz2"
            download(ASR_URL, asr_arc)
            extract_asr(asr_arc, ASR_DIR)

    if not is_ready():
        raise RuntimeError("Verification failed after fetching sherpa-onnx assets.")

    print("Ready:")
    print(f"  AAR: {AAR_PATH.stat().st_size / (1024 * 1024):.1f} MB")
    print(f"  TTS: {dir_size_mb(TTS_DIR):.1f} MB ({', '.join(sorted(p.name for p in TTS_DIR.iterdir()))})")
    print(f"  ASR: {dir_size_mb(ASR_DIR):.1f} MB ({', '.join(sorted(p.name for p in ASR_DIR.iterdir()))})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
