"""Format checks for the Pine scripts.

This is not a compiler: TradingView compiles Pine only in its own editor.
It checks the house style.

Usage: python pine_lint.py [FILE ...]   (default: every script under this folder)
"""

import re
import sys
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent

MAX_LINE_LENGTH = 80
TAB_STOP = 4

FILE_NAME = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*\.pine$")
STRING = re.compile(r"'[^']*'|\"[^\"]*\"")
PADDED_GAP = re.compile(r"(?<=\S) {2,}(?=\S)")
INPUT = re.compile(r"^(\w+)\s*=\s*input(\.\w+)?\(")
CONDITIONAL_TA = re.compile(r"(\band\b|\bor\b|\?|:(?!=)).*\bta\.\w+\(")


@dataclass(frozen=True)
class Issue:
    path: Path
    line: int
    rule: str
    message: str

    def __str__(self) -> str:
        return f"{self.path.name}:{self.line}: {self.rule}: {self.message}"


def code_of(line: str) -> str:
    return STRING.sub(lambda m: m.group(0)[0] * len(m.group(0)), line)


def is_aligned(column: int, lines: list[str], index: int) -> bool:
    if column % TAB_STOP == 0:
        return True

    for neighbour in (index - 1, index + 1):
        if 0 <= neighbour < len(lines):
            other = lines[neighbour]
            if column < len(other) and other[column] != " " and other[column - 1] == " ":
                return True

    return False


def check_lines(path: Path, lines: list[str]) -> list[Issue]:
    issues = []

    for index, line in enumerate(lines):
        number = index + 1
        code = code_of(line)

        if len(line) > MAX_LINE_LENGTH:
            issues.append(Issue(path, number, "line-length", f"{len(line)} > {MAX_LINE_LENGTH} characters"))

        if line != line.rstrip() or "\t" in line:
            issues.append(Issue(path, number, "whitespace", "trailing whitespace or tab"))

        if "//" in code and not line.startswith("//@"):
            issues.append(Issue(path, number, "comment", "comments are not used; only //@ directives"))

        for gap in PADDED_GAP.finditer(code):
            if not code.startswith(" " * gap.start()) and not is_aligned(gap.end(), lines, index):
                issues.append(Issue(path, number, "alignment", f"column {gap.end()} is not on a tab stop"))

        if CONDITIONAL_TA.search(code):
            issues.append(Issue(path, number, "conditional-ta", "call ta.* on every bar, not inside and/or/?:"))

        match = INPUT.match(line)
        if match and not match.group(1).startswith("in_"):
            issues.append(Issue(path, number, "input-name", f"input {match.group(1)} should start with in_"))

    return issues


def lint_file(path: Path) -> list[Issue]:
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines()
    issues = []

    if not FILE_NAME.match(path.name):
        issues.append(Issue(path, 1, "file-name", "use kebab-case file names"))

    if not lines or lines[0] != "//@version=6":
        issues.append(Issue(path, 1, "version", "first line must be //@version=6"))

    issues += check_lines(path, lines)

    return issues


def main(argv: list[str]) -> int:
    paths = [Path(arg) for arg in argv] or sorted(ROOT.glob("*/*.pine"))
    issues = [issue for path in paths for issue in lint_file(path)]

    for issue in issues:
        print(issue)

    print(f"{len(paths)} files checked, {len(issues)} issues")
    return 1 if issues else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
