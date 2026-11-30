# /// script
# dependencies = ["playwright>=1.45"]
# ///
"""Check a built document the way a reader meets it.
   uv run --script check.py doc.html [shots-dir]
At 1440px and 390px, light and dark: no console or page errors, no failed resource, no sideways scrolling.
Also: every in-page link lands on an id, no id is used twice, every link to another local file points at a
file that exists, and both print views (?print and ?print=<first chapter>) load without errors.
With shots-dir, saves one screenshot per width and theme there. Exit code 1 on any failure.
Browser: CHROME=/path, else Chromium or Chrome on PATH, else Playwright's own (uvx playwright install chromium)."""
import os, shutil, sys
from pathlib import Path
from urllib.parse import unquote, urlsplit
from playwright.sync_api import sync_playwright

if len(sys.argv) < 2 or not Path(sys.argv[1]).is_file():
    sys.exit('usage: uv run --script check.py doc.html [shots-dir]')
html = Path(sys.argv[1]).resolve()
shots = Path(sys.argv[2]).resolve() if len(sys.argv) > 2 else None
url = html.as_uri()
mac = ['/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/Applications/Chromium.app/Contents/MacOS/Chromium']
browser_path = os.environ.get('CHROME') or next(
    (p for p in [shutil.which(b) for b in ('chromium-browser', 'chromium', 'google-chrome', 'google-chrome-stable')] + mac
     if p and Path(p).exists()), None)
fails = []


def watch(page, errors):
    page.on('console', lambda m: m.type == 'error' and errors.append('console: ' + m.text))
    page.on('pageerror', lambda e: errors.append('script error: ' + str(e)))
    page.on('requestfailed', lambda r: errors.append('could not load ' + unquote(r.url)))


with sync_playwright() as p:
    browser = p.chromium.launch(executable_path=browser_path) if browser_path else p.chromium.launch()
    first = None
    for width in (1440, 390):
        for theme in ('light', 'dark'):
            page = browser.new_page(viewport={'width': width, 'height': 900}, color_scheme=theme)
            errors = []
            watch(page, errors)
            page.goto(url)
            page.wait_for_load_state('load')
            where = f'{width}px {theme}'
            for e in dict.fromkeys(errors):
                fails.append(f'{where}: {e}')
            over = page.evaluate('document.documentElement.scrollWidth - document.documentElement.clientWidth')
            if over > 0:
                wide = page.evaluate('''() => [...document.querySelectorAll('.content *')]
                  .filter(e => !e.closest('pre, .tw, .svg') && e.getBoundingClientRect().right > document.documentElement.clientWidth + 1)
                  .slice(0, 5).map(e => e.tagName.toLowerCase() + (e.className ? '.' + e.className : ''))''')
                fails.append(f'{where}: page scrolls sideways by {over}px; widest: {wide}')
            if width == 1440 and theme == 'light':
                broken = page.evaluate('''() => [...document.querySelectorAll('a[href^="#"]')]
                  .map(a => decodeURIComponent(a.getAttribute('href').slice(1)))
                  .filter(id => id && !document.getElementById(id))''')
                for b in sorted(set(broken)):
                    fails.append(f'broken in-page link: #{b}')
                dupes = page.evaluate('''() => { const seen = {}, d = new Set();
                  document.querySelectorAll('[id]').forEach(e => { if (seen[e.id]) d.add(e.id); seen[e.id] = 1; });
                  return [...d]; }''')
                for d in sorted(dupes):
                    fails.append(f'id used twice: {d}')
                hrefs = page.evaluate('''() => [...document.querySelectorAll('a[href]')].map(a => a.getAttribute('href'))''')
                for h in sorted(set(hrefs)):
                    parts = urlsplit(h)
                    if parts.scheme or h.startswith('#') or not parts.path or '?' in h:
                        continue
                    if not (html.parent / unquote(parts.path)).exists():
                        fails.append(f'link to a missing file: {h}')
                first = page.evaluate('''() => (document.querySelector('.content > section[id]') || {}).id''')
            if shots:
                shots.mkdir(parents=True, exist_ok=True)
                page.screenshot(path=str(shots / f'{html.stem}-{width}-{theme}.png'))
            page.close()
    for query in ['?print'] + ([f'?print={first}'] if first else []):
        page = browser.new_page(viewport={'width': 1000, 'height': 1400})
        errors = []
        watch(page, errors)
        page.goto(url + query)
        page.wait_for_load_state('load')
        for e in dict.fromkeys(errors):
            fails.append(f'print view {query}: {e}')
        page.close()
    browser.close()

md = html.with_suffix('.md')
words = len(md.read_text().split()) if md.exists() else None
print(f'{html.name}: ' + ('OK' if not fails else f'{len(fails)} problem(s)') + (f', {words} words of Markdown' if words else ''))
for f in fails:
    print('  ' + f)
sys.exit(1 if fails else 0)
