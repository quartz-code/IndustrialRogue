"""Build the portable listening page with only Python's standard library."""
from base64 import b64encode
from pathlib import Path
import sys

root = Path(__file__).parent
page = (root / "index.html").read_text(encoding="utf-8")
for name in ("Kuzma.jpg", "Rails.jpg", "Blackout.jpg", "Runaway.jpg", "EightSteps.mp3"):
    mime = "audio/mpeg" if name.endswith(".mp3") else "image/jpeg"
    data = b64encode((root / name).read_bytes()).decode("ascii")
    assert page.count(name) == 1
    page = page.replace(name, f"data:{mime};base64,{data}")
Path(sys.argv[1]).write_text(page, encoding="utf-8")
