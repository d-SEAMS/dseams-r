"""Synchronize the R package and engine tag with the Cog release version."""

import argparse
from datetime import date
from pathlib import Path
import re


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version")
    parser.add_argument("release_date", type=date.fromisoformat)
    args = parser.parse_args()
    version_pattern = r"[0-9]+\.[0-9]+\.[0-9]+"
    if not re.fullmatch(version_pattern, args.version):
        parser.error("version must have the form X.Y.Z")

    root = Path(__file__).resolve().parents[1]
    version = args.version
    released = args.release_date.isoformat()
    date_pattern = r"[0-9]{4}-[0-9]{2}-[0-9]{2}"
    codemeta_fields = [
        (rf'^(  "version": "){version_pattern}(",)$', version),
        (rf'^(      "description": "R package version ){version_pattern}(")$', version),
        (rf'^(  "datePublished": "){date_pattern}(",)$', released),
        (rf'^(  "dateModified": "){date_pattern}(",)$', released),
        # The citation of the package itself. The other references carry a year.
        (rf'^(      "datePublished": "){date_pattern}(",)$', released),
    ]
    updates = {
        "DESCRIPTION": [
            (rf"^(Version: ){version_pattern}()$", version),
            (rf"^(Date: ){date_pattern}()$", released),
        ],
        "tools/seams-core.ref": [(rf"^(SEAMS_CORE_REF=)(?:v{version_pattern}|[0-9a-f]{{40}})()$", "v" + version)],
        "src/Makevars.win": [(rf"""(?<=\s)(-DSEAMS_LANG_VERSION='"){version_pattern}("')""", version)],
        "CITATION.cff": [
            (rf'^(version: "){version_pattern}(")$', version),
            (rf"^(date-released: ){date_pattern}()$", released),
        ],
        "codemeta.json": codemeta_fields,
        "tests/testthat/codemeta.json": codemeta_fields,
        "tests/testthat/test-api.R": [
            (rf'^(  expect_identical\(dseams_version\(\), "){version_pattern}("\))$', version),
        ],
        "pixi.toml": [(rf'^(version = "){version_pattern}(")$', version)],
    }

    rendered = {}
    for filename, fields in updates.items():
        path = root / filename
        text = path.read_text(encoding="utf-8")
        for pattern, value in fields:
            text, count = re.subn(
                pattern,
                lambda match: match[1] + value + match[2],
                text,
                flags=re.MULTILINE,
            )
            if count != 1:
                parser.error(f"{filename}: expected one match for {pattern}, got {count}")
        rendered[path] = text

    draft_path = root / "docs" / "ropensci-submission.md"
    draft = draft_path.read_text(encoding="utf-8")
    description = rendered[root / "DESCRIPTION"]
    fence = r"(Paste the full DESCRIPTION file inside a code block below:\n\n```\n).*?(\n```)"
    draft, count = re.subn(
        fence,
        lambda match: match[1] + description.removesuffix("\n") + match[2],
        draft,
        flags=re.DOTALL,
    )
    if count != 1:
        parser.error(f"{draft_path.relative_to(root)}: expected one DESCRIPTION fence, got {count}")
    rendered[draft_path] = draft

    for path, text in rendered.items():
        path.write_text(text, encoding="utf-8")


if __name__ == "__main__":
    main()
