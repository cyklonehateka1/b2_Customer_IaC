#!/usr/bin/env bash
# How often search and AI bots read the shop. Run on the server: bot-reads.sh [days]
# The nginx log is shared by every site on the server, so counts are rough.
set -euo pipefail
DAYS="${1:-7}"

zcat -f /var/log/nginx/access.log* 2>/dev/null \
  | grep -a -E 'Googlebot|bingbot|OAI-SearchBot|ChatGPT-User|PerplexityBot|GPTBot|ClaudeBot|Google-Extended|meta-externalagent' \
  | python3 -c '
import re, sys
from datetime import datetime, timedelta, timezone

days = int(sys.argv[1])
since = datetime.now(timezone.utc) - timedelta(days=days)
bots = ["Googlebot", "bingbot", "OAI-SearchBot", "ChatGPT-User", "PerplexityBot",
        "GPTBot", "ClaudeBot", "Google-Extended", "meta-externalagent"]
line_re = re.compile(r"\[([^\]]+)\] \"[A-Z]+ (\S+) [^\"]*\" (\d{3}) ")
product_re = re.compile(r"^/product/([0-9a-f-]{36})/?(?:\?|$)")
seen = {b: {"all": 0, "products": set(), "codes": {}} for b in bots}

for line in sys.stdin:
    m = line_re.search(line)
    if not m:
        continue
    try:
        at = datetime.strptime(m.group(1), "%d/%b/%Y:%H:%M:%S %z")
    except ValueError:
        continue
    if at < since:
        continue
    bot = next((b for b in bots if b in line), None)
    if not bot:
        continue
    s = seen[bot]
    s["all"] += 1
    p = product_re.match(m.group(2))
    if p:
        s["products"].add(p.group(1))
        s["codes"][m.group(3)] = s["codes"].get(m.group(3), 0) + 1

print(f"Last {days} days (from {since:%Y-%m-%d %H:%M} UTC)")
print("{:<20}{:>9}{:>10}  {}".format("bot", "requests", "products", "product status codes"))
for b in bots:
    s = seen[b]
    codes = " ".join(f"{c}:{n}" for c, n in sorted(s["codes"].items())) or "-"
    print("{:<20}{:>9}{:>10}  {}".format(b, s["all"], len(s["products"]), codes))
' "$DAYS"
