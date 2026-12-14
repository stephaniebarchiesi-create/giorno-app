"""Reassemble only the three synthetic JPEGs from a downloaded simulator job log."""
from pathlib import Path
import base64
import re
import sys

log = Path(sys.argv[1]).read_text(encoding="utf-8-sig")
out = Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for screen in ("Today", "Editor", "History"):
    lines = re.findall(rf"GIORNO_{screen}_(\d+)=([A-Za-z0-9+/=]+)", log)
    parts = {int(n): data for n, data in lines}
    if not parts or sorted(parts) != list(range(0, len(parts)*960, 960)):
        raise ValueError(f"Missing {screen} chunks")
    image = base64.b64decode("".join(parts[n] for n in sorted(parts)), validate=True)
    if not image.startswith(b"\xff\xd8") or not image.endswith(b"\xff\xd9"):
        raise ValueError(f"Invalid {screen} JPEG")
    (out / f"{screen}.jpg").write_bytes(image)
