#!/usr/bin/env python3
"""Tạo hai danh sách từ để đo G2P ngoài 200 từ của đề thi. Chỉ dùng trên máy dev.

  python3 tool/holdout_words.py <thư mục ra>
  fvm dart run tool/g2p_report.dart <thư mục ra>/dev.tsv

Lấy từ thông dụng có mặt trong cả hai từ điển gold của misaki và trong Britfone.
Phiên âm đối chiếu lấy từ hai nguồn đó; nguồn gốc của chúng chưa rõ (docs/licenses.md)
nên tệp sinh ra không được commit và không được đưa vào app. Từ có SHA256 chẵn vào
dev.tsv để chỉnh luật, từ lẻ vào test.tsv để đo.
"""
import hashlib
import json
import re
import sys
import urllib.request
from pathlib import Path

RAW = "https://raw.githubusercontent.com/"
MISAKI = RAW + "hexgrad/misaki/fba1236595f2d2bf21d414ba6e57d25256afada3/misaki/data/"
BRITFONE = RAW + "JoseLlarena/Britfone/1062be14adc96c358f2087ac5449d72130c7a6f4/britfone.main.3.0.1.csv"
COMMON = RAW + "first20hours/google-10000-english/d0736d492489198e4f9d650c7ab4143bc14c1e9e/google-10000-english-usa-no-swears.txt"
LIMIT = 3000


def get(url):
    with urllib.request.urlopen(url) as response:
        return response.read().decode("utf-8-sig")


def misaki(entry):
    """Âm vị misaki sang ký hiệu của exam_words.tsv."""
    if isinstance(entry, dict):
        entry = entry["DEFAULT"]
    for old, new in (("ɛː", "eə"), ("a", "æ"), ("ɾ", "t"), ("ʔ", "t"), ("ᵊ", "ə"), ("ᵻ", "ɪ")):
        entry = entry.replace(old, new)
    return entry


def main():
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    us, gb = (json.loads(get(MISAKI + f"{a}_gold.json")) for a in ("us", "gb"))
    britfone = {}
    for line in get(BRITFONE).splitlines():
        word, _, ipa = line.partition(",")
        word = re.sub(r"\(\d+\)$", "", word.strip()).lower()
        ipa = ipa.replace(" ", "").replace("ɛə", "eə").replace("ɐ", "ʌ")
        britfone.setdefault(word, []).append(ipa)
    exam = Path(__file__).resolve().parents[1] / "assets/g2p/exam_words.tsv"
    used = {line.split("\t")[0] for line in exam.read_text(encoding="utf-8").splitlines()}
    words = [w for w in get(COMMON).split()
             if len(w) > 2 and w in us and w in gb and w in britfone and w not in used][:LIMIT]
    lists = {"dev": [], "test": []}
    for w in words:
        uk = " / ".join(dict.fromkeys([misaki(gb[w]), *britfone[w]]))
        half = "test" if hashlib.sha256(w.encode()).digest()[-1] % 2 else "dev"
        lists[half].append(f"{w}\t{misaki(us[w])}\t{uk}")
    for name, lines in lists.items():
        (out / f"{name}.tsv").write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(name, len(lines), "từ")


if __name__ == "__main__":
    main()
