#!/usr/bin/env python3
"""Chép lại audio của tool/g2p_audio.dart bằng Whisper base.en rồi liệt kê từ nghe ra khác.

  uv run --with faster-whisper python tool/g2p_transcribe.py <thư mục audio>

Đây là kiểm phụ: Whisper đoán theo ngữ cảnh và viết chính tả Mỹ, nên từ bị liệt kê phải nghe lại.
"""
import re
import sys
from pathlib import Path

from faster_whisper import WhisperModel

model = WhisperModel("base.en", device="cpu", compute_type="int8", cpu_threads=8)
for accent in ("us", "uk"):
    files = sorted(Path(sys.argv[1], accent).glob("*.wav"))
    missed = []
    for file in files:
        segments, _ = model.transcribe(str(file), language="en", beam_size=5)
        text = " ".join(s.text.strip() for s in segments)
        if file.stem not in re.findall(r"[a-z]+", text.lower()):
            missed.append(f"  {file.stem}: {text}")
    print(f"{accent}: nghe ra khác {len(missed)}/{len(files)}")
    print("\n".join(missed))
