#!/usr/bin/env bash
# Tests the JWT-protected books API. Requires curl and jq.
# Env vars: API_URL TOKEN_URL AUDIENCE READER_ID READER_SECRET WRITER_ID WRITER_SECRET
set -uo pipefail

for v in API_URL TOKEN_URL AUDIENCE READER_ID READER_SECRET WRITER_ID WRITER_SECRET; do
  if [[ -z "${!v:-}" ]]; then
    echo "Missing required env var: $v" >&2
    exit 2
  fi
done

get_token () {
  local url="$1" client_id="$2" client_secret="$3" scope="$4" audience="$5"
  local args=(
    -sS -X POST "$url"
    -H "Content-Type: application/x-www-form-urlencoded"
    --data-urlencode "grant_type=client_credentials"
    --data-urlencode "client_id=$client_id"
    --data-urlencode "client_secret=$client_secret"
  )
  [[ -n "$scope"    ]] && args+=(--data-urlencode "scope=$scope")
  [[ -n "$audience" ]] && args+=(--data-urlencode "audience=$audience")

  curl "${args[@]}" | jq -r .access_token
}

# Auth0 requires the audience parameter.
READER_TOKEN=$(get_token "$TOKEN_URL" "$READER_ID" "$READER_SECRET" "books:read" "$AUDIENCE")
WRITER_TOKEN=$(get_token "$TOKEN_URL" "$WRITER_ID" "$WRITER_SECRET" "books:write" "$AUDIENCE")

if [[ -z "$READER_TOKEN" || "$READER_TOKEN" == "null" || -z "$WRITER_TOKEN" || "$WRITER_TOKEN" == "null" ]]; then
  echo "Failed to obtain tokens from $TOKEN_URL (check client IDs, secrets, audience, and API authorization)" >&2
  exit 2
fi

failures=0
check () {
  local name="$1" expected="$2"; shift 2
  local actual
  actual=$(curl -s -o /dev/null -w "%{http_code}" "$@")
  if [[ "$actual" == "$expected" ]]; then
    echo "PASS: $name (HTTP $actual)"
  else
    echo "FAIL: $name (expected $expected, got $actual)"
    failures=$((failures + 1))
  fi
}

check "no token -> 401"          401 "$API_URL"
check "reader POST -> 403"       403 -X POST -H "Authorization: Bearer $READER_TOKEN" "$API_URL"
check "reader GET -> 200"        200 -H "Authorization: Bearer $READER_TOKEN" "$API_URL"
check "writer POST -> 200"       200 -X POST -H "Authorization: Bearer $WRITER_TOKEN" "$API_URL"

if (( failures > 0 )); then
  echo "$failures check(s) failed"
  exit 1
fi
echo "All checks passed"
