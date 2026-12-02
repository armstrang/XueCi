#!/usr/bin/env python3
"""Fetch sherpa-onnx Android AAR + offline Mandarin TTS & ASR models at build time,
and pack the models as deterministic .tar.xz archives for one-time in-app extraction.

Usage:
    python3 mobile/tool/fetch_sherpa.py [--force]

Outputs (gitignored; bundled into APK/AAB so runtime is 100% offline):
- mobile/android/app/libs/sherpa-onnx.aar
- mobile/android/app/src/main/assets/sherpa/tts.tar.xz + tts.sha256
- mobile/android/app/src/main/assets/sherpa/asr.tar.xz + asr.sha256
"""

import argparse
import hashlib
import lzma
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
TTS_PACK = ASSETS_SHERPA / "tts.tar.xz"
TTS_STAMP = ASSETS_SHERPA / "tts.sha256"
ASR_PACK = ASSETS_SHERPA / "asr.tar.xz"
ASR_STAMP = ASSETS_SHERPA / "asr.sha256"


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


def pack_dir_to_tar_xz(src_dir: Path, out_pack: Path, out_stamp: Path) -> None:
    """Packs flat files from src_dir into a deterministic USTAR .tar.xz + .sha256 stamp."""
    out_pack.parent.mkdir(parents=True, exist_ok=True)
    files = sorted(p for p in src_dir.iterdir() if p.is_file())
    if not files:
        raise RuntimeError(f"No files to pack in {src_dir}")

    raw_bytes = sum(p.stat().st_size for p in files)
    detail = ", ".join(f"{p.name} {p.stat().st_size / (1024 * 1024):.1f}M" for p in files)
    print(f"  Packing {out_pack.name} from {raw_bytes / (1024 * 1024):.1f} MB ({detail})")

    tmp_pack = out_pack.with_suffix(".xz.part")
    try:
        with lzma.open(tmp_pack, mode="wb", format=lzma.FORMAT_XZ, preset=6) as xz:
            with tarfile.open(fileobj=xz, mode="w|", format=tarfile.USTAR_FORMAT) as tf:
                for p in files:
                    info = tarfile.TarInfo(name=p.name)
                    info.size = p.stat().st_size
                    info.mode = 0o644
                    info.mtime = 0
                    info.uid = 0
                    info.gid = 0
                    info.uname = ""
                    info.gname = ""
                    with open(p, "rb") as fh:
                        tf.addfile(info, fh)
        os.replace(tmp_pack, out_pack)
    except Exception:
        tmp_pack.unlink(missing_ok=True)
        raise

    h = hashlib.sha256()
    with open(out_pack, "rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 256), b""):
            h.update(chunk)
    stamp = h.hexdigest()[:24]
    out_stamp.write_text(stamp + "\n", encoding="utf-8")
    packed_mb = out_pack.stat().st_size / (1024 * 1024)
    print(f"  -> {out_pack.name}: {packed_mb:.1f} MB (sha256:{stamp})")


def stage_tts(archive: Path, out_dir: Path) -> None:
    out_dir.mkdir(parents=True, exist_ok=True)
    # Keep core model + lightweight text-normalization FSTs; omit duplicate rule.far (~160+ MB uncompressed)
    # since phone/date/number/new_heteronym FSTs + Dart pinyin.dart already cover normalization.
    wanted_names = {
        "model.onnx",
        "lexicon.txt",
        "tokens.txt",
        "phone.fst",
        "date.fst",
        "number.fst",
        "new_heteronym.fst",
    }
    with tarfile.open(archive, "r:bz2") as tf:
        for member in tf.getmembers():
            if not member.isfile():
                continue
            name = Path(member.name).name
            if name in wanted_names:
                src = tf.extractfile(member)
                if src is None:
                    continue
                with open(out_dir / name, "wb") as dst:
                    shutil.copyfileobj(src, dst)
    required = ["model.onnx", "lexicon.txt", "tokens.txt"]
    missing = [f for f in required if not (out_dir / f).is_file() or (out_dir / f).stat().st_size == 0]
    if missing:
        raise RuntimeError(f"Missing required TTS files in {out_dir}: {missing}")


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
            elif name.startswith("encoder") and name.endswith(".int8.onnx"):
                candidates["encoder"] = (name, member)
            elif name.startswith("joiner") and name.endswith(".int8.onnx"):
                candidates["joiner"] = (name, member)
            elif name.startswith("decoder") and name.endswith(".onnx"):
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


def cleanup_legacy_dirs() -> None:
    """Remove any legacy uncompressed assets/sherpa/{tts,asr} directories so APK only ships .tar.xz packs."""
    for sub in ("tts", "asr"):
        d = ASSETS_SHERPA / sub
        if d.is_dir():
            shutil.rmtree(d)


def is_ready() -> bool:
    return (
        AAR_PATH.is_file()
        and AAR_PATH.stat().st_size > 100_000
        and TTS_PACK.is_file()
        and TTS_PACK.stat().st_size > 100_000
        and TTS_STAMP.is_file()
        and ASR_PACK.is_file()
        and ASR_PACK.stat().st_size > 100_000
        and ASR_STAMP.is_file()
        and not (ASSETS_SHERPA / "tts").exists()
        and not (ASSETS_SHERPA / "asr").exists()
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch sherpa-onnx Android AAR and pack Mandarin speech models.")
    parser.add_argument("--force", action="store_true", help="Re-download and re-pack even if assets already exist.")
    args = parser.parse_args()

    cleanup_legacy_dirs()

    if not args.force and is_ready():
        print("sherpa-onnx AAR + packed Mandarin TTS/ASR archives already present:")
        print(f"  AAR: {AAR_PATH.stat().st_size / (1024 * 1024):.1f} MB")
        print(f"  TTS pack: {TTS_PACK.stat().st_size / (1024 * 1024):.1f} MB ({TTS_STAMP.read_text().strip()})")
        print(f"  ASR pack: {ASR_PACK.stat().st_size / (1024 * 1024):.1f} MB ({ASR_STAMP.read_text().strip()})")
        return 0

    with tempfile.TemporaryDirectory(prefix="xueci-sherpa-") as tmp_str:
        tmp = Path(tmp_str)
        if args.force or not AAR_PATH.is_file():
            download(AAR_URL, AAR_PATH)

        if args.force or not (TTS_PACK.is_file() and TTS_STAMP.is_file()):
            tts_arc = tmp / "vits-icefall-zh-aishell3.tar.bz2"
            download(TTS_URL, tts_arc)
            tts_stage = tmp / "tts_stage"
            stage_tts(tts_arc, tts_stage)
            pack_dir_to_tar_xz(tts_stage, TTS_PACK, TTS_STAMP)

        if args.force or not (ASR_PACK.is_file() and ASR_STAMP.is_file()):
            asr_arc = tmp / "sherpa-onnx-streaming-zipformer-zh-14M.tar.bz2"
            download(ASR_URL, asr_arc)
            asr_stage = tmp / "asr_stage"
            stage_asr(asr_arc, asr_stage)
            pack_dir_to_tar_xz(asr_stage, ASR_PACK, ASR_STAMP)

    if not is_ready():
        raise RuntimeError("Verification failed after fetching & packing sherpa-onnx assets.")

    print("Ready:")
    print(f"  AAR: {AAR_PATH.stat().st_size / (1024 * 1024):.1f} MB")
    print(f"  TTS pack: {TTS_PACK.stat().st_size / (1024 * 1024):.1f} MB ({TTS_STAMP.read_text().strip()})")
    print(f"  ASR pack: {ASR_PACK.stat().st_size / (1024 * 1024):.1f} MB ({ASR_STAMP.read_text().strip()})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
