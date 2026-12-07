#!/usr/bin/env python3
"""Add and validate SEO and plain-text index metadata in the generated pkgdown site."""

from __future__ import annotations

import argparse
import html
from html.parser import HTMLParser
import json
from pathlib import Path
import re
import sys
from urllib.parse import urljoin
import xml.etree.ElementTree as ET

BASE_URL = "https://r.dseams.info/"
SITE_TITLE = "dseams for R | Molecular Simulation Structure Analysis"
SITE_DESCRIPTION = (
    "R package for classifying ice, cages, rings, and bond-orientational "
    "order in molecular dynamics trajectories with the d-SEAMS engine."
)
REPOSITORY = "https://github.com/d-SEAMS/dseams-r"
DOI_URL = "https://doi.org/10.1021/acs.jcim.0c00031"
IMAGE_URL = "https://dseams.info/images/og-card.png"
REPO_ROOT = Path(__file__).resolve().parent.parent
NOINDEX_PAGES = {"404.html", "AGENTS.html"}


def package_version() -> str:
    desc = REPO_ROOT / "DESCRIPTION"
    if desc.is_file():
        match = re.search(
            r"^Version:\s*([^\s]+)", desc.read_text(encoding="utf-8"), re.M
        )
        if match:
            return match.group(1)
    return ""


def canonical_url(root: Path, page: Path) -> str:
    relative = page.relative_to(root).as_posix()
    if relative == "index.html":
        relative = ""
    elif relative.endswith("/index.html"):
        relative = relative[: -len("index.html")]
    return urljoin(BASE_URL, relative)


def attributes(tag: str) -> dict[str, str]:
    return {
        name.lower(): html.unescape(value)
        for name, _, value in re.findall(
            r"""([:\w-]+)\s*=\s*(["'])(.*?)\2""", tag, flags=re.DOTALL
        )
    }


def strip_existing_metadata(document: str) -> str:
    def keep_meta(match: re.Match[str]) -> str:
        attrs = attributes(match.group(0))
        name = attrs.get("name", "").lower()
        prop = attrs.get("property", "").lower()
        if name in {
            "description",
            "twitter:card",
            "twitter:title",
            "twitter:description",
            "twitter:image",
        }:
            return ""
        if prop.startswith("og:"):
            return ""
        return match.group(0)

    def keep_link(match: re.Match[str]) -> str:
        attrs = attributes(match.group(0))
        rel = attrs.get("rel", "").lower().split()
        if "canonical" in rel:
            return ""
        if "alternate" in rel and attrs.get("title") == "LLMs Index":
            return ""
        return match.group(0)

    document = re.sub(r"<meta\b[^>]*>", keep_meta, document, flags=re.IGNORECASE)
    return re.sub(r"<link\b[^>]*>", keep_link, document, flags=re.IGNORECASE)


def page_title(document: str, page: Path, root: Path) -> str:
    match = re.search(
        r"<title\b[^>]*>(.*?)</title>", document, re.IGNORECASE | re.DOTALL
    )
    title = (
        re.sub(r"<[^>]+>", "", html.unescape(match.group(1))).strip()
        if match
        else page.stem.replace(".", " ").replace("_", " ").replace("-", " ").title()
    )
    suffix = f" | {SITE_TITLE}"
    if title.endswith(suffix):
        title = title[: -len(suffix)]
    return SITE_TITLE if page == root / "index.html" else f"{title}{suffix}"


def structured_data(
    canonical: str, title: str, description: str, version: str
) -> dict[str, object]:
    citation = {"@type": "ScholarlyArticle", "@id": DOI_URL}
    common = {
        "name": title,
        "description": description,
        "url": canonical,
        "codeRepository": REPOSITORY,
        "license": "https://spdx.org/licenses/MIT.html",
        "citation": citation,
    }
    app_node: dict[str, object] = {
        "@type": "SoftwareApplication",
        **common,
        "applicationCategory": "ScientificApplication",
        "operatingSystem": "Linux, macOS, Windows",
    }
    code_node: dict[str, object] = {
        "@type": "SoftwareSourceCode",
        **common,
        "programmingLanguage": ["R", "C++"],
        "runtimePlatform": "R",
    }
    if version:
        app_node["softwareVersion"] = version
        code_node["version"] = version
    return {
        "@context": "https://schema.org",
        "@graph": [app_node, code_node],
    }


def publish_llms(root: Path) -> None:
    llms_src = REPO_ROOT / "llms.txt"
    if not llms_src.is_file():
        raise ValueError(f"missing {llms_src}")
    llms_text = llms_src.read_text(encoding="utf-8")
    (root / "llms.txt").write_text(llms_text, encoding="utf-8")

    sections = [llms_text.strip()]
    for rel in ("README.md", "DESCRIPTION", "NEWS.md"):
        src = REPO_ROOT / rel
        if src.is_file():
            sections.append(
                f"<!-- source: {rel} -->\n\n{src.read_text(encoding='utf-8').strip()}"
            )
    for folder, suffix in (("vignettes", ".Rmd"), ("docs", ".md"), ("man", ".Rd")):
        directory = REPO_ROOT / folder
        if directory.is_dir():
            for page in sorted(directory.rglob(f"*{suffix}")):
                if page.name == "ropensci-submission.md":
                    continue
                rel = page.relative_to(REPO_ROOT).as_posix()
                sections.append(
                    f"<!-- source: {rel} -->\n\n{page.read_text(encoding='utf-8').strip()}"
                )
    (root / "llms-full.txt").write_text(
        "\n\n---\n\n".join(sections) + "\n", encoding="utf-8"
    )


def enhance(root: Path) -> None:
    pages = sorted(root.rglob("*.html"))
    if not pages:
        raise ValueError(f"no HTML pages found under {root}")
    version = package_version()

    urls: list[str] = []
    for page in pages:
        relative_posix = page.relative_to(root).as_posix()
        document = page.read_text(encoding="utf-8")
        title = page_title(document, page, root)
        already_noindex = bool(
            re.search(
                r'<meta\b(?=[^>]*\bname\s*=\s*["\']robots["\'])(?=[^>]*\bcontent\s*=\s*["\'][^"\']*noindex)',
                document,
                re.IGNORECASE,
            )
        )
        force_noindex = relative_posix in NOINDEX_PAGES
        noindex = already_noindex or force_noindex
        existing_canonical = re.search(
            r'<link\b(?=[^>]*\brel\s*=\s*["\']canonical["\'])[^>]*\bhref\s*=\s*(["\'])(.*?)\1',
            document,
            re.IGNORECASE,
        )
        canonical = (
            html.unescape(existing_canonical.group(2))
            if already_noindex and existing_canonical
            else canonical_url(root, page)
        )
        short_title = title.removesuffix(f" | {SITE_TITLE}")
        description = (
            SITE_DESCRIPTION
            if page == root / "index.html"
            else f"{short_title}. {SITE_DESCRIPTION}"
        )
        document = strip_existing_metadata(document)
        escaped_title = html.escape(title, quote=True)
        escaped_description = html.escape(description, quote=True)
        escaped_url = html.escape(canonical, quote=True)
        robots_tag = (
            '<meta name="robots" content="noindex">\n'
            if force_noindex and not already_noindex
            else ""
        )
        metadata = f"""
{robots_tag}<meta name="description" content="{escaped_description}">
<link rel="canonical" href="{escaped_url}">
<link rel="alternate" type="text/plain" title="LLMs Index" href="{BASE_URL}llms.txt">
<meta property="og:type" content="website">
<meta property="og:site_name" content="{html.escape(SITE_TITLE, quote=True)}">
<meta property="og:title" content="{escaped_title}">
<meta property="og:description" content="{escaped_description}">
<meta property="og:url" content="{escaped_url}">
<meta property="og:image" content="{IMAGE_URL}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{escaped_title}">
<meta name="twitter:description" content="{escaped_description}">
<meta name="twitter:image" content="{IMAGE_URL}">
<script type="application/ld+json">{json.dumps(structured_data(canonical, title, description, version), separators=(",", ":"))}</script>
"""
        document, count = re.subn(
            r"(<title\b[^>]*>).*?(</title>)",
            lambda match: f"{match.group(1)}{escaped_title}{match.group(2)}{metadata}",
            document,
            count=1,
            flags=re.IGNORECASE | re.DOTALL,
        )
        if count != 1:
            document, count = re.subn(
                r"(<head\b[^>]*>)",
                lambda match: f"{match.group(1)}\n<title>{escaped_title}</title>{metadata}",
                document,
                count=1,
                flags=re.IGNORECASE,
            )
        if count != 1:
            raise ValueError(f"could not update head in {page.relative_to(root)}")
        page.write_text(document, encoding="utf-8")
        if not noindex:
            urls.append(canonical)

    sitemap = ET.Element(
        "urlset", xmlns="http://www.sitemaps.org/schemas/sitemap/0.9"
    )
    for url in urls:
        entry = ET.SubElement(sitemap, "url")
        ET.SubElement(entry, "loc").text = url
    ET.ElementTree(sitemap).write(
        root / "sitemap.xml", encoding="utf-8", xml_declaration=True
    )
    (root / "robots.txt").write_text(
        "User-agent: *\n"
        "Allow: /\n"
        "Content-Signal: search=yes, ai-input=yes, ai-train=yes\n"
        "\n"
        f"Sitemap: {BASE_URL}sitemap.xml\n"
        "\n"
        f"# Markdown index: {BASE_URL}llms.txt\n"
        f"# Full documentation: {BASE_URL}llms-full.txt\n",
        encoding="utf-8",
    )
    publish_llms(root)


class MetadataParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.title = ""
        self._in_title = False
        self.meta: list[dict[str, str]] = []
        self.links: list[dict[str, str]] = []
        self.json_ld: list[object] = []
        self._in_json_ld = False
        self._json_buffer: list[str] = []

    def handle_starttag(self, tag: str, attrs: list[tuple[str, str | None]]) -> None:
        values = {key.lower(): value or "" for key, value in attrs}
        if tag == "title":
            self._in_title = True
        elif tag == "meta":
            self.meta.append(values)
        elif tag == "link":
            self.links.append(values)
        elif tag == "script" and values.get("type", "").lower() == "application/ld+json":
            self._in_json_ld = True
            self._json_buffer = []

    def handle_endtag(self, tag: str) -> None:
        if tag == "title":
            self._in_title = False
        elif tag == "script" and self._in_json_ld:
            self._in_json_ld = False
            try:
                self.json_ld.append(json.loads("".join(self._json_buffer)))
            except json.JSONDecodeError:
                self.json_ld.append(None)

    def handle_data(self, data: str) -> None:
        if self._in_title:
            self.title += data
        if self._in_json_ld:
            self._json_buffer.append(data)


def validate(root: Path) -> None:
    pages = sorted(root.rglob("*.html"))
    if not pages:
        raise ValueError(f"no HTML pages found under {root}")
    expected_urls: set[str] = set()
    errors: list[str] = []

    for page in pages:
        relative = page.relative_to(root)
        parser = MetadataParser()
        parser.feed(page.read_text(encoding="utf-8"))
        expected = canonical_url(root, page)
        noindex = any(
            item.get("name", "").lower() == "robots"
            and "noindex" in item.get("content", "").lower().split(",")
            for item in parser.meta
        )
        if relative.as_posix() in NOINDEX_PAGES and not noindex:
            errors.append(f"{relative}: must be marked noindex")
        canonicals = [
            item.get("href", "")
            for item in parser.links
            if "canonical" in item.get("rel", "").lower().split()
        ]
        if not parser.title.strip():
            errors.append(f"{relative}: missing title")
        descriptions = [
            item.get("content", "")
            for item in parser.meta
            if item.get("name", "").lower() == "description"
        ]
        if len(descriptions) != 1 or not descriptions[0]:
            errors.append(f"{relative}: must have exactly one meta description")
        if noindex:
            if len(canonicals) != 1 or not canonicals[0].startswith(BASE_URL):
                errors.append(
                    f"{relative}: noindex page must have exactly one custom-domain canonical"
                )
        elif canonicals != [expected]:
            errors.append(f"{relative}: must have exactly one canonical, {expected}")
        else:
            expected_urls.add(expected)
        for prop in ("og:type", "og:title", "og:description", "og:url", "og:image"):
            matching = [
                item.get("content", "")
                for item in parser.meta
                if item.get("property", "").lower() == prop
            ]
            if len(matching) != 1 or not matching[0]:
                errors.append(f"{relative}: must have exactly one {prop}")
        for name in (
            "twitter:card",
            "twitter:title",
            "twitter:description",
            "twitter:image",
        ):
            matching = [
                item.get("content", "")
                for item in parser.meta
                if item.get("name", "").lower() == name
            ]
            if len(matching) != 1 or not matching[0]:
                errors.append(f"{relative}: must have exactly one {name}")

        nodes = []
        for block in parser.json_ld:
            if isinstance(block, dict):
                graph = block.get("@graph", [])
                nodes.extend(graph if isinstance(graph, list) else [])
        for schema_type in ("SoftwareApplication", "SoftwareSourceCode"):
            matching = [
                node for node in nodes
                if isinstance(node, dict) and node.get("@type") == schema_type
            ]
            if not matching:
                errors.append(f"{relative}: missing JSON-LD {schema_type}")
            elif DOI_URL not in json.dumps(matching):
                errors.append(f"{relative}: {schema_type} does not cite {DOI_URL}")
            elif schema_type == "SoftwareApplication" and not any(
                node.get("softwareVersion") for node in matching
            ):
                errors.append(f"{relative}: SoftwareApplication missing softwareVersion")

    sitemap_path = root / "sitemap.xml"
    if not sitemap_path.exists():
        errors.append("missing sitemap.xml")
    else:
        namespace = {"sm": "http://www.sitemaps.org/schemas/sitemap/0.9"}
        actual_urls = {
            element.text or ""
            for element in ET.parse(sitemap_path).findall(".//sm:loc", namespace)
        }
        if actual_urls != expected_urls:
            errors.append("sitemap.xml does not contain exactly every indexable HTML page")

    for asset in ("llms.txt", "llms-full.txt"):
        target = root / asset
        if not target.is_file() or target.stat().st_size == 0:
            errors.append(f"missing {asset}")

    robots_path = root / "robots.txt"
    if not robots_path.exists():
        errors.append("missing robots.txt")
    else:
        robots = robots_path.read_text(encoding="utf-8")
        if "User-agent: *" not in robots or "Allow: /" not in robots:
            errors.append("robots.txt must allow all crawlers")
        if "Content-Signal:" not in robots:
            errors.append("robots.txt must include Content-Signal directive")
        if f"Sitemap: {BASE_URL}sitemap.xml" not in robots:
            errors.append("robots.txt must name the custom-domain sitemap")

    if errors:
        raise ValueError("\n".join(errors))
    print(f"Validated SEO metadata on {len(pages)} HTML pages.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("site", type=Path)
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    try:
        validate(args.site) if args.check else enhance(args.site)
    except ValueError as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
