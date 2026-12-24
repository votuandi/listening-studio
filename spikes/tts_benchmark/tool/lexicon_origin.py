#!/usr/bin/env python3
"""So lexicon-en-us.txt (từ điển của Kitten) với espeak-ng để biết nguồn gốc. Chỉ dùng trên máy dev.

  uv run --no-project --with espeakng_loader --with "phonemizer>=3.4" python tool/lexicon_origin.py <lexicon-en-us.txt>

espeak-ng (GPL-3.0) chỉ chạy như một công cụ kiểm tra; không phần nào của nó vào repo hay app.
"""
import random
import re
import sys
import urllib.request

import espeakng_loader
from phonemizer.backend import EspeakBackend
from phonemizer.backend.espeak.wrapper import EspeakWrapper

RAW = "https://raw.githubusercontent.com/"
CMUDICT = RAW + "cmusphinx/cmudict/74790861f652b15e4ac49015a90074ad62a27690/cmudict.dict"
EN_LIST = RAW + "espeak-ng/espeak-ng/10da8e2886b576196784534e7baad2776406018a/dictsource/en_list"


def get(url, encoding):
    with urllib.request.urlopen(url) as response:
        return response.read().decode(encoding).splitlines()


lexicon = {}
with open(sys.argv[1], encoding="utf-8") as lines:
    for line in lines:
        if "||" in line and not line.startswith("#"):
            word, phones = line.rstrip("\n").split(" || ", 1)
            if " " not in word:
                lexicon[word] = phones.replace(" ", "")

EspeakWrapper.set_library(espeakng_loader.get_library_path())
if hasattr(EspeakWrapper, "set_data_path"):
    EspeakWrapper.set_data_path(espeakng_loader.get_data_path())
backend = EspeakBackend("en-us", with_stress=True, preserve_punctuation=False)
random.seed(1)
words = random.sample([w for w in lexicon if w.isalpha()], 3000)
spoken = [p.strip().replace(" ", "") for p in backend.phonemize(words, strip=True)]
same = sum(p == lexicon[w] for w, p in zip(words, spoken))
version = ".".join(map(str, backend.version()))
print(f"trùng từng ký tự với espeak-ng {version}: {same}/{len(words)}")

cmudict = {re.sub(r"\(\d\)$", "", line.split()[0]) for line in get(CMUDICT, "latin-1")}
en_list = set()
for line in get(EN_LIST, "utf-8"):
    line = re.sub(r"^\?\S+\s+", "", line.split("//")[0].strip())
    if line and not line.startswith(("(", "_")):
        en_list.add(line.split()[0].lower())
only = en_list - cmudict
print(f"từ chỉ có ở en_list, không có ở CMUdict: {len(only & lexicon.keys())}/{len(only)} nằm trong tệp")
