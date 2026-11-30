# Formula5 NPI Registry

User documentation for the Formula5 NPI Registry: every provider in the CMS
NPPES registry, one row per NPI, geocoded and refreshed monthly, shared to
Snowflake in a free and a premium tier.

Read the guide: [docs/user-guide/npi-registry-user-guide.html](docs/user-guide/npi-registry-user-guide.html)
(download and open it in a browser; GitHub shows HTML as source). The
Markdown source is beside it.

Questions and corrections: info@formula5.com.

## Editing the guide

The HTML is built from the Markdown with pandoc and never edited by hand.
You need pandoc 3, Chromium or Chrome, python3 and `uv`.

```sh
docs/build/build.sh docs/user-guide/npi-registry-user-guide.md          # add --pdf for a PDF
uv run --script docs/build/check.py docs/user-guide/npi-registry-user-guide.html
```

Commit the Markdown and the rebuilt HTML together.
