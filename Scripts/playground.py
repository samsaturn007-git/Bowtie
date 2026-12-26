#!/usr/bin/env python3
"""Bundle the browser playground as an offline HTML download."""
from base64 import b64encode
from pathlib import Path

root = Path(__file__).resolve().parents[1]
docs = root / "docs"
page = (docs / "index.html").read_text()
coast = b64encode((root / "Resources/Coast.png").read_bytes()).decode("ascii")
style = (docs / "playground.css").read_text().replace("../Resources/Coast.png", "data:image/png;base64," + coast)
script = (docs / "playground.js").read_text()
page = page.replace('<link rel="stylesheet" href="playground.css">', f"<style>{style}</style>")
page = page.replace('<script src="playground.js" defer></script>', "")
page = page.replace("</body>", f"<script>{script}</script></body>")
out = root / "dist/Bowtie-Playground.html"
out.parent.mkdir(exist_ok=True)
out.write_text(page)
print(out)
