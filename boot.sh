#!/usr/bin/env bash
# Startup bootstrap for the flow-relay codespace.
# 1) start the relay on :8080
# 2) try to flip port 8080 to public via the GitHub API
# 3) write a status report back into the repo so it can be read from outside
set -u
cd /workspaces/flow-relay || exit 0

# already running? skip
if ! curl -s --max-time 2 http://127.0.0.1:8080/health >/dev/null 2>&1; then
  nohup node relay.js > /tmp/relay.log 2>&1 &
  sleep 2
fi

VIS="skip"
if [ -n "${GITHUB_TOKEN:-}" ] && [ -n "${CODESPACE_NAME:-}" ]; then
  VIS=$(curl -s -X PATCH \
    -H "Authorization: Bearer $GITHUB_TOKEN" \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/user/codespaces/$CODESPACE_NAME/ports/8080" \
    -d '{"visibility":"public"}' | tr -d '\n' | cut -c1-400)
fi

SELF=$(curl -s --max-time 3 http://127.0.0.1:8080/health)
UP=$(curl -s --max-time 6 http://127.0.0.1:8080/um/fapi/v1/ping)

{
  echo "time=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "slug=${CODESPACE_NAME:-none}"
  echo "self=$SELF"
  echo "upstream=$UP"
  echo "patch=$VIS"
} > status.txt

git add status.txt >/dev/null 2>&1
git -c user.name=flow-relay -c user.email=relay@local commit -m "relay status $(date -u +%H:%M:%S)" >/dev/null 2>&1
git push origin HEAD >/dev/null 2>&1
