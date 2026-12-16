#!/usr/bin/env bash
# Shares the GUI over a temporary public link (a Cloudflare quick tunnel), from this
# computer, for as long as this script runs:
#
#     gui/share.sh
#
# Needs Julia and cloudflared (brew install cloudflared); no Cloudflare account. The
# link is random and stops working when the script stops (Ctrl-C). The Mac is kept
# awake meanwhile; keep it plugged in. Visitors see the page and the documentation
# (the Docs link), not the source code, and their files stay in their browser: the
# server reads and writes none.
set -euo pipefail
cd "$(dirname "$0")"
command -v cloudflared >/dev/null || { echo "Install cloudflared first: brew install cloudflared"; exit 1; }

# The Docs link serves the built documentation (not the source); build it if missing.
[ -f ../docs/build/index.html ] || julia --project=../docs ../docs/make.jl

log=$(mktemp)
cloudflared tunnel --no-autoupdate --url http://localhost:8080 >"$log" 2>&1 &
tunnel=$!
trap 'kill $tunnel 2>/dev/null; rm -f "$log"' EXIT

url=""
for _ in $(seq 60); do
    url=$(grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' "$log" | head -n 1 || true)
    [ -n "$url" ] && break
    sleep 1
done
if [ -z "$url" ]; then
    echo "cloudflared did not start:"; cat "$log"
    if grep -q "status 429" "$log"; then
        echo "Cloudflare is limiting new quick tunnels (429). Wait a while, then run this again."
    fi
    exit 1
fi

# Cloudflare can take minutes to publish a link's address, or never do it, and until then
# nobody can open it. Its own nameserver is asked: other resolvers would remember an early "no such name".
host=${url#https://}
echo "Waiting for Cloudflare to publish the link (up to 5 minutes)…"
published=""
for _ in $(seq 60); do
    published=$(dig +short +time=3 +tries=1 "$host" @kevin.ns.cloudflare.com 2>/dev/null |
        grep -E '^[0-9.]+$' || true)
    [ -n "$published" ] && break
    sleep 5
done
if [ -z "$published" ]; then
    echo "Cloudflare made the link $url but has not published its address, so it would not"
    echo "open for anyone. The GUI is not at fault: try again later, or run it on this"
    echo "computer only with: julia gui/run.jl"
    exit 1
fi

echo "Public link: $url  (send this once the GUI says it is serving)"
caffeinate -dims julia run.jl "$url"
