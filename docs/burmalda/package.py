"""Pack the offline review page. Run from the repository root after arsenal capture."""
import base64
from pathlib import Path
import sys

here = Path(__file__).resolve().parent
captures = here.parents[1] / ".local-test" / "b09-shots"
page = (here / "index.html").read_text(encoding="utf-8")
page = page.replace("'01-transform.png'", "$('frame').src")
for name in ("00-reveal.png", "01-transform.png", "02-hunt.png", "../../assets/audio/director.mp3",
             "../v0.4.2/01_rack.png", "../v0.4.2/12_installed.png", "../v0.4.2/16_three.png"):
    path = captures / Path(name).name if name.startswith("../v0.") else here / name
    mime = "image/png" if path.suffix == ".png" else "audio/mpeg"
    if page.count(name) != 1:
        raise ValueError(f"Expected a single reference to {name}")
    page = page.replace(name, "data:" + mime + ";base64," + base64.b64encode(path.read_bytes()).decode())
page = page.replace("Архив v0.4.2.", "Снимок v0.4.2.8.")
Path(sys.argv[1]).write_text(page, encoding="utf-8")
