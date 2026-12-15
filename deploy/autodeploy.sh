#!/bin/bash
# Run as root by snore-autodeploy.timer every 2 minutes: if origin/main moved, pull, sync and
# restart snore-web. Installed as a root-owned copy, /usr/local/sbin/snore-autodeploy (pi can
# write ~/snore-tracker), so changes to this file need deploy/install.sh.
# git and uv run as pi, so the checkout and .venv stay pi's. Compares against the last
# *successful* deploy, not HEAD, so a failed sync is retried.
set -euo pipefail
APP=/home/pi/snore-tracker
STATE=/var/lib/snore-tracker-deployed
as_pi() { runuser -u pi -- env HOME=/home/pi "$@"; }

as_pi git -C "$APP" fetch -q origin main
target=$(as_pi git -C "$APP" rev-parse origin/main)
[ "$(cat "$STATE" 2>/dev/null || true)" = "$target" ] && exit 0
# Swapping packages under a running analysis could break it; the next tick retries.
# snore-analyze is a oneshot: "activating" while it runs. A recording is unaffected.
analyze=$(systemctl is-active snore-analyze.service || true)
if [ "$analyze" = active ] || [ "$analyze" = activating ]; then
  echo "snore-analyze is running, deploying later"
  exit 0
fi
as_pi git -C "$APP" merge -q --ff-only "$target"
as_pi /home/pi/.local/bin/uv sync -q --frozen --no-dev --project "$APP"
systemctl restart snore-web.service
echo "$target" > "$STATE"
echo "deployed ${target:0:7}"
