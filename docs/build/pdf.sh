#!/usr/bin/env bash
# Print a built document to A4 PDF with headless Chromium or Chrome.
#   pdf.sh doc.html                      whole document -> doc.pdf, with a contents page carrying page numbers
#   pdf.sh doc.html <section-id> [out]   one chapter or section -> out (default: doc-<section-id>.pdf beside doc.html)
# Readers get the same section export from the PDF button next to every heading (browser print dialog).
# Set CHROME=/path/to/browser to choose the browser.
set -euo pipefail
kit="$(cd "$(dirname "$0")" && pwd)"
[ -f "${1:-}" ] || { echo "usage: pdf.sh doc.html [section-id [out.pdf]]" >&2; exit 1; }
browser="${CHROME:-}"
if [ -z "$browser" ]; then
  for b in chromium-browser chromium google-chrome google-chrome-stable \
           "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" "/Applications/Chromium.app/Contents/MacOS/Chromium"; do
    if command -v "$b" >/dev/null 2>&1; then browser="$(command -v "$b")"; break; fi
  done
fi
[ -n "$browser" ] || { echo "pdf.sh: Chromium or Chrome is needed (or set CHROME=/path/to/browser)" >&2; exit 1; }
command -v python3 >/dev/null || { echo "pdf.sh: python3 is needed" >&2; exit 1; }
command -v uv >/dev/null || { echo "pdf.sh: uv is needed for the contents page numbers (https://docs.astral.sh/uv/)" >&2; exit 1; }
abspath() { python3 -c 'import os,sys; print(os.path.abspath(sys.argv[1]))' "$1"; }
html="$(abspath "$1")"; section="${2:-}"; out="${3:-}"
if [ -n "$section" ]; then
  grep -q "<section id=\"$section\"" "$html" || { echo "pdf.sh: no section with id $section in $html" >&2; exit 1; }
  out="${out:-${html%.html}-$section.pdf}"
else
  out="${out:-${html%.html}.pdf}"
fi
out="$(abspath "$out")"; mkdir -p "$(dirname "$out")"
# Print into a work file and move it into place only when every pass succeeded, so a failed run never
# leaves a half-made PDF where the real one belongs.
work="$(dirname "$out")/.$(basename "$out").work.pdf"
log="$(mktemp)"; trap 'rm -f "$log" "$work"' EXIT
url() { python3 -c 'import pathlib,sys; print(pathlib.Path(sys.argv[1]).as_uri() + "?" + sys.argv[2])' "$html" "$1"; }
print_pdf() {  # print_pdf <query>; clears the work file first so a silent browser failure cannot pass as success
  rm -f "$work"
  "$browser" --headless=new --disable-gpu --no-pdf-header-footer --virtual-time-budget=10000 \
    --print-to-pdf="$work" "$(url "$1")" >"$log" 2>&1 || true
  [ -s "$work" ] || { echo "pdf.sh: the browser wrote no PDF for $html. Its output:" >&2; cat "$log" >&2; exit 1; }
}
if [ -n "$section" ]; then
  print_pdf "print=$(python3 -c 'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1]))' "$section")"
else
  # Two passes: the first finds the page of every heading, the second writes those into the contents page.
  print_pdf "print"
  pages="$(uv run --quiet --script "$kit/pdf_pages.py" "$work" "$html")"
  print_pdf "print&pages=$pages"
  [ "$(uv run --quiet --script "$kit/pdf_pages.py" "$work" "$html")" = "$pages" ] || { echo "pdf.sh: contents page numbers moved between passes" >&2; exit 1; }
fi
mv "$work" "$out"
echo "printed $out"
