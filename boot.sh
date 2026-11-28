#!/usr/bin/env bash
# flow-relay codespace bootstrap
set -u
cd /workspaces/flow-relay || exit 0

LOG=/tmp/bootstrap.log
: > "$LOG"
REPO="${GITHUB_REPOSITORY:-2843854180-lgtm/flow-relay}"
STATUS_FILE=status.txt

if ! curl -s --max-time 2 http://127.0.0.1:8080/health >/dev/null 2>&1; then
  nohup node relay.js >> "$LOG" 2>&1 &
  sleep 2
fi

publish_status() {
  note="$1"
  {
    echo "time=$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "slug=${CODESPACE_NAME:-none}"
    echo "repo=$REPO"
    echo "note=$note"
    echo "gh_path=$(command -v gh || echo none)"
    echo "self=$(curl -s --max-time 3 http://127.0.0.1:8080/health)"
    echo "upstream=$(curl -s --max-time 6 http://127.0.0.1:8080/um/fapi/v1/ping)"
    echo "--- gh attempt ---"
    echo "${GH_OUT:-}"
    echo "--- api attempt ---"
    echo "${API_OUT:-}"
  } > "$STATUS_FILE"

  [ -n "${GITHUB_TOKEN:-}" ] || return 0
  b64=$(base64 -w0 "$STATUS_FILE")
  sha=$(curl -s -H "Authorization: Bearer $GITHUB_TOKEN" \
        "https://api.github.com/repos/$REPO/contents/$STATUS_FILE" \
        | grep -o '"sha":"[^"]*"' | head -1 | cut -d'"' -f4)
  if [ -n "$sha" ]; then
    body=$(printf '{"message":"relay status","content":"%s","sha":"%s"}' "$b64" "$sha")
  else
    body=$(printf '{"message":"relay status","content":"%s"}' "$b64")
  fi
  curl -s -X PUT -H "Authorization: Bearer $GITHUB_TOKEN" \
    -H "Accept: application/vnd.github+json" \
    "https://api.github.com/repos/$REPO/contents/$STATUS_FILE" \
    -d "$body" >> "$LOG" 2>&1
}

GH_OUT=""
API_OUT=""
for i in 1 2 3; do
  if command -v gh >/dev/null 2>&1 && [ -n "${CODESPACE_NAME:-}" ]; then
    GH_OUT=$(gh codespace ports visibility 8080:public -c "$CODESPACE_NAME" 2>&1 | tail -c 300)
  fi
  if [ -n "${GITHUB_TOKEN:-}" ]; then
    API_OUT=$(curl -s -X PATCH \
      -H "Authorization: Bearer $GITHUB_TOKEN" \
      -H "Accept: application/vnd.github+json" \
      "https://api.github.com/user/codespaces/$CODESPACE_NAME/ports/8080" \
      -d '{"visibility":"public"}' | tr -d '\n' | cut -c1-300)
  fi
  publish_status "attempt $i"
  sleep 40
done
