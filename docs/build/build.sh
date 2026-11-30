#!/usr/bin/env bash
# Build one document: Markdown -> one self-contained HTML file, optionally its PDF too.
#   build.sh path/to/doc.md            -> path/to/doc.html
#   build.sh path/to/doc.md --pdf      -> also path/to/doc.pdf (whole document, contents page numbered)
# Run from anywhere. Paths inside the document (diagrams/, code-from src=) are relative to the document.
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"
command -v pandoc >/dev/null || { echo "build.sh: pandoc 3 is needed (https://pandoc.org/installing.html)" >&2; exit 1; }
[ -f "${1:-}" ] && { [ -z "${2:-}" ] || [ "$2" = "--pdf" ]; } || { echo "usage: build.sh path/to/doc.md [--pdf]" >&2; exit 1; }
dir="$(cd "$(dirname "$1")" && pwd)"; name="$(basename "$1" .md)"
cd "$dir"
rm -f "$name.html"   # a failed build must not leave the last good page looking current
pandoc -d "$kit/defaults.yaml" "$name.md" -o "$name.html"
echo "built $dir/$name.html ($(wc -w < "$name.md" | tr -d ' ') words of Markdown)"
if [ "${2:-}" = "--pdf" ]; then "$kit/pdf.sh" "$dir/$name.html"; fi
