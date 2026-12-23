"""Write the indicators into one self-contained HTML page."""
from __future__ import annotations

import json

from .indicators import ROOT, export, run


def main() -> None:
    results = run()
    export(results)
    data = json.dumps(results, ensure_ascii=False).replace("<", "\\u003c")
    page = (ROOT / "patent_demo/template.html").read_text(encoding="utf-8")
    (ROOT / "reports/dashboard.html").write_text(page.replace("/*DATA*/null", data), encoding="utf-8")


if __name__ == "__main__":
    main()
