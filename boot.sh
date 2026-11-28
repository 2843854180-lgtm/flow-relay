#!/usr/bin/env bash
# Startup bootstrap for the flow-relay codespace.
# 1) start the relay on :8080
# 2) keep trying to flip port 8080 to public (gh cli first, then REST API)
# 3) write a status report back into the repo so it can be read from outside
set -u
cd /workspaces/flow-relay || exit 0

LOG=/tmp/bootstrap.log
: > "$LOG"

start_relay() {
  if curl -s --max-time 2 http://127.0.0.1:8080/health >/dev/null 2>&1; then return; fi
  nohup node relay.js >> "$LOG" 2>&1 &
  sleep 2
}

report() {
  local note="$1"
  {
    echo "time=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "slug=${CODESPACE_NAME:-none}"
    echo "note=$note"
    echo "self=$(curl -s --max-time 3 http://127.0.0.1:8080/health)"
    echo "upstream=$(curl -s --max-time 6 http://127.0.0.1:8080/um/fapi/v1/ping)"
    echo "gh=$(command -v gh || echo none)"
    echo "--- gh attempt ---"
    echo "${GH_OUT:-}"
    echo "--- api attempt ---"
    echo "${API_OUT:-}"
  } > status.txt
  git add status.txt >/dev/null 2>&1
  git -c user.name=flow-relay -c user.email=relay@local commit -m "relay status $(date -u +%H:%M:%S)" >/dev/null 2>&1
  git push origin HEAD >> "$LOG" 2>&1
}

start_relay

GH_OUT=""
API_OUT=""
for i in 1 2 3 4 5 6 7 8 9 10; do
  if command -v gh >/dev/null 2>&1 && [ -n "${CODESPACE_NAME:-}" ]; then
    GH_OUT=$(gh codespace ports visibility 8080:public -c "$CODESPACE_NAME" 2>&1 | tail -c 300)
  fi
  if [ -z "$(printf '%s' "${GH_OUT:-}" | grep -i 'public' || true)" ] && [ -n "${GITHUB_TOKEN:-}" ]; then
    API_OUT=$(curl -s -X PATCH \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/user/codespaces/$CODESPACE_NAME/ports/8080" \
      -d '{"visibility":"public"}' | tr -d '\n' | cut -c1-300)
  fi
  report "attempt $i"
  sleep 45
done

report "done"
