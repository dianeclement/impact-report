#!/usr/bin/env bash
# Re-publish the Coaching Impact Report to GitHub Pages.
#
# The Claude artifact is the canonical copy. Nothing syncs automatically, so run
# this whenever the artifact changes and you want the public page to match.
#
#   1. Export index.html from the artifact (Claude can save it for you, or use
#      the artifact's own Download option).
#   2. ./publish.sh /path/to/the/exported/index.html
#
# It strips the artifact viewer's outer HTML wrapper, adds the noindex tag and a
# dated snapshot line, then commits and pushes.

set -euo pipefail

SRC="${1:-}"
if [[ -z "$SRC" || ! -f "$SRC" ]]; then
  echo "usage: ./publish.sh /path/to/exported/index.html" >&2
  exit 1
fi

cd "$(dirname "$0")"
TODAY_LONG="$(date '+%-d %B %Y')"

python3 -I - "$SRC" index.html "$TODAY_LONG" <<'PY'
import sys, re
src, dst, today = sys.argv[1], sys.argv[2], sys.argv[3]
h = open(src, encoding='utf-8').read()

# The artifact export wraps the real document in a viewer shell. Keep the inner one.
first = h.find('<!doctype html>')
second = h.find('<!doctype html>', first + 1)
if second > 0:
    h = h[second:]
h = h.rstrip()
if h.endswith('</body></html>'):
    h = h[:-len('</body></html>')].rstrip()
if not h.endswith('</html>'):
    raise SystemExit('unexpected file ending: ' + h[-80:])

# Keep the page out of search results.
if 'name="robots"' not in h:
    h = h.replace('<head>', '<head>\n<meta name="robots" content="noindex, nofollow">', 1)

# Stamp it as a snapshot so a stale mirror is obvious rather than silent.
h = re.sub(
    r'<strong>This page is a snapshot published on [^<]*</strong>',
    f'<strong>This page is a snapshot published on {today}.</strong>', h)
if 'This page is a snapshot published on' not in h:
    marker = '    Figures read from the coaching data source'
    if marker in h:
        h = h.replace(marker,
            f'    <strong>This page is a snapshot published on {today}.</strong> The living version is the\n'
            '    Claude artifact it was exported from; changes made there do not appear here.\n'
            + marker, 1)

open(dst, 'w', encoding='utf-8').write(h)
print(f'index.html rebuilt ({len(h):,} bytes), snapshot dated {today}')
PY

if git diff --quiet -- index.html; then
  echo "No change to index.html — nothing to publish."
  exit 0
fi

git add index.html
git commit -q -m "Coaching Impact Report — snapshot of ${TODAY_LONG}

Exported from the Claude artifact that remains the canonical copy.

Co-Authored-By: Claude Opus 5 <noreply@anthropic.com>"
git push -q origin main
echo "Pushed. https://dianeclement.github.io/impact-report/ updates in about a minute."
