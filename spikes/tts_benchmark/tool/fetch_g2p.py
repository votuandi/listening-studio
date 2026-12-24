#!/usr/bin/env python3
"""Tải CMUdict (BSD-2-Clause) đúng commit, kiểm SHA256, đặt vào assets/g2p/ (không commit).

  python3 tool/fetch_g2p.py
"""
import hashlib
import urllib.request
from pathlib import Path

COMMIT = "74790861f652b15e4ac49015a90074ad62a27690"
FILES = {
    "cmudict.dict": "81917843c7f44ce2b094ac63873c2c7a4cf802040792c455ba3ca406891c3d22",
    "LICENSE": "bd4ce8e44170a5f9f481310ca85c51de3c4f851a65e679b40e603b143bd3542a",
}
ASSETS = Path(__file__).resolve().parents[1] / "assets/g2p"

for name, sha256 in FILES.items():
    url = f"https://raw.githubusercontent.com/cmusphinx/cmudict/{COMMIT}/{name}"
    with urllib.request.urlopen(url) as response:
        data = response.read()
    actual = hashlib.sha256(data).hexdigest()
    if actual != sha256:
        raise SystemExit(f"SHA256 sai: {name} ({actual})")
    target = ASSETS / ("cmudict.dict" if name == "cmudict.dict" else "cmudict-LICENSE.txt")
    target.write_bytes(data)
    print(f"{target.name}: {len(data) / 2**20:.1f} MB")
