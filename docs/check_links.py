#!/usr/bin/env python3
"""Checks the links in the files under docs/ and the guides at the top.

Fails when a link names a file or a heading that does not exist, and when
a file of the spec or of docs/design has no link from its folder's
README.md: the tables there are how a reader finds the file a task
touches, so a file missing from them is never read. Links to the web are
not followed.

Also fails when a file outside docs/ names a file under docs/, as a
comment in the code does with docs/design/sync.md#merging, and the file
or the heading is not there. The files looked at are the ones git tracks
or would track, so this needs a git repository.
"""
import pathlib
import re
import subprocess
import sys

DOCS = pathlib.Path(__file__).resolve().parent
ROOT = DOCS.parent
INDEXED = (DOCS / "spec", DOCS / "design")

FENCE = re.compile(r"^```.*?^```", re.MULTILINE | re.DOTALL)
CODE = re.compile(r"`[^`\n]*`")
# The text of a link may wrap onto the next line.
LINK = re.compile(r"\[[^\]]*\]\(([^)\s]+)\)")
HEADING = re.compile(r"^#+\s+(.*?)\s*$", re.MULTILINE)
POINTER = re.compile(r"docs/[\w/.-]+\.md(?:#[\w-]+)?")


def blank(match):
    """Blanks a match out but keeps its newlines, so line numbers hold."""
    return re.sub(r"[^\n]", " ", match.group(0))


def anchors(text):
    """The anchors GitHub gives a file's headings."""
    found = set()
    for title in HEADING.findall(FENCE.sub(blank, text)):
        slug = re.sub(r"[^\w\- ]", "", title.lower()).replace(" ", "-")
        found.add(slug)
    return found


def sources():
    """The files outside docs/ that git tracks or would track, but for Markdown."""
    listed = subprocess.run(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard"],
        cwd=ROOT,
        capture_output=True,
        check=True,
    ).stdout.decode()
    for name in sorted(filter(None, listed.split("\0"))):
        path = ROOT / name
        if path.is_file() and path.suffix != ".md" and DOCS not in path.parents:
            yield path


def pointers(texts):
    """The problems in the paths into docs/ that the files outside it give."""
    problems = []
    for path in sources():
        text = path.read_text(errors="ignore")
        for found in POINTER.finditer(text):
            name, _, anchor = found.group(0).partition("#")
            where = f"{path.relative_to(ROOT)}:{text.count(chr(10), 0, found.start()) + 1}"
            if ROOT / name not in texts:
                problems.append(f"{where}: no file {found.group(0)}")
            elif anchor and anchor not in anchors(texts[ROOT / name]):
                problems.append(f"{where}: no heading {found.group(0)}")
    return problems


def main():
    problems = []
    paths = sorted(DOCS.rglob("*.md")) + sorted(ROOT.glob("*.md"))
    texts = {path: path.read_text() for path in paths}
    linked = {}  # file -> the files it links to
    for path, text in texts.items():
        prose = CODE.sub(blank, FENCE.sub(blank, text))
        for link in LINK.finditer(prose):
            target = link.group(1)
            if re.match(r"[a-z][a-z0-9+.-]*:", target):
                continue
            where = f"{path.relative_to(ROOT)}:{prose.count(chr(10), 0, link.start()) + 1}"
            name, _, anchor = target.partition("#")
            file = (path.parent / name).resolve() if name else path
            if file not in texts:
                # A link to a source file or a folder: its headings are
                # not read, so it may name none.
                if anchor or not file.exists() or ROOT not in file.parents:
                    problems.append(f"{where}: no file {target}")
                continue
            linked.setdefault(path, set()).add(file)
            if anchor and anchor not in anchors(texts[file]):
                problems.append(f"{where}: no heading {target}")
    for folder in INDEXED:
        index = folder / "README.md"
        for path in texts:
            if folder in path.parents and path != index and path not in linked.get(index, ()):
                problems.append(
                    f"{path.relative_to(ROOT)}: not in the tables of {index.relative_to(ROOT)}"
                )
    try:
        problems += pointers(texts)
    except (OSError, subprocess.CalledProcessError):
        problems.append("docs/check_links.py: needs git, and a git repository")
    for problem in problems:
        print(problem, file=sys.stderr)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())