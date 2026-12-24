#!/usr/bin/env python3
"""Tải model benchmark, kiểm SHA256, giữ các tệp cần dùng và cắt khúc vào assets/models/.

  python3 tool/fetch_models.py [--cache DIR]

Tệp được cắt 8 MB vì rootBundle nạp cả asset vào RAM; assets/models/ không commit.
Bản giải nén nằm ở <cache>/unpacked/<model>, dùng cho tool/host_run.dart.
"""
import argparse
import hashlib
import json
import shutil
import tarfile
import urllib.request
from pathlib import Path

RELEASE = "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/"
LEXICON = ("lexicon-en-us.txt", "8b67ae549a465eee78f92ecb74644ad90c3c58ce65f19c68baf85878a10ef73a")
MODELS = {
    "kokoro-int8-multi-lang-v1_0": (
        "72c347230107ef8a31098ec4d468a605244beef5f1ed00db97efa13518800653",
        ["model.int8.onnx", "voices.bin", "tokens.txt", "lexicon-us-en.txt", "lexicon-gb-en.txt", "LICENSE"]),
    "kitten-nano-en-v0_8-int8": (
        "6fa5be852612ce761094ba74ee6123b4fc4acfefa79bf64dc63acae4a83af2fd",
        ["model.int8.onnx", "voices.bin", "tokens.txt", "LICENSE"]),
    "kitten-micro-en-v0_8": (
        "85faaea7511ca9d1d2f251fed0a4553bdf0d1ee046102fa60ddd8046c751f76f",
        ["model.onnx", "voices.bin", "tokens.txt", "LICENSE"]),
}
CHUNK = 8 * 1024 * 1024
ASSETS = Path(__file__).resolve().parents[1] / "assets/models"


def fetch(cache, name, sha256):
    path = cache / name
    if not path.exists():
        part = path.with_suffix(".part")
        print("tải", name)
        urllib.request.urlretrieve(RELEASE + name, part)
        part.rename(path)
    with path.open("rb") as handle:
        actual = hashlib.file_digest(handle, "sha256").hexdigest()
    if actual != sha256:
        raise SystemExit(f"SHA256 sai: {path} ({actual}); xoá tệp rồi chạy lại")
    return path


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--cache", type=Path, default=Path.home() / ".cache/ls-spike-models")
    cache = parser.parse_args().cache
    cache.mkdir(parents=True, exist_ok=True)
    for old in ASSETS.glob("*.bin"):
        old.unlink()
    index = {}
    for model, (sha256, wanted) in MODELS.items():
        target = cache / "unpacked" / model
        shutil.rmtree(target, ignore_errors=True)
        target.mkdir(parents=True)
        with tarfile.open(fetch(cache, model + ".tar.bz2", sha256)) as tar:
            for name in wanted:
                with tar.extractfile(f"{model}/{name}") as src, (target / name).open("wb") as dst:
                    shutil.copyfileobj(src, dst)
        if model.startswith("kitten"):
            shutil.copy(fetch(cache, *LEXICON), target / LEXICON[0])
        files = []
        for file in sorted(target.iterdir()):
            chunks = []
            with file.open("rb") as handle:
                while data := handle.read(CHUNK):
                    chunk = f"{model}.{file.name}.{len(chunks):03}.bin"
                    (ASSETS / chunk).write_bytes(data)
                    chunks.append(chunk)
            files.append({"name": file.name, "size": file.stat().st_size, "chunks": chunks})
        index[model] = files
        print(f"{model}: {sum(f['size'] for f in files) / 2**20:.0f} MB")
    (ASSETS / "index.json").write_text(json.dumps(index, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
