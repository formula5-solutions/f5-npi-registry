# /// script
# dependencies = ["pypdf>=5,<7"]
# ///
"""Print {heading id: page} of a first-pass PDF as URL-encoded JSON, for pdf.sh's second pass.
Chromium names a PDF destination after every element id, so no text matching is needed."""
import json, re, sys
from pathlib import Path
from urllib.parse import quote, unquote
from pypdf import PdfReader

reader = PdfReader(sys.argv[1])
named = {unquote(k.lstrip('/')): v for k, v in reader.named_destinations.items()}
ids = re.findall(r'<section id="([^"]+)" class="level[12]', Path(sys.argv[2]).read_text(encoding='utf-8'))
missing = [i for i in ids if i not in named]
if missing:
    sys.exit('no PDF destination for: ' + ', '.join(missing))
print(quote(json.dumps({i: reader.get_destination_page_number(named[i]) + 1 for i in ids}, separators=(',', ':'))))
