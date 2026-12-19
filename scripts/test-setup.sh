#!/usr/bin/env bash
# Verifies the Keycloak + PostgreSQL Compose setup end to end:
#   1. Docker Compose services exist and are running
#   2. PostgreSQL is healthy and accepts connections
#   3. Keycloak answers HTTP on the published port
#   4. The master realm's OIDC discovery document is served
#   5. The bootstrap admin can obtain a token (real login against Keycloak)
#
# Usage: ./scripts/test-setup.sh            (run from anywhere)
# Override defaults with env vars: KC_URL, KC_ADMIN_USER, KC_ADMIN_PASSWORD, WAIT_SECONDS

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1

KC_URL="${KC_URL:-http://localhost:8080}"
KC_ADMIN_USER="${KC_ADMIN_USER:-admin}"
KC_ADMIN_PASSWORD="${KC_ADMIN_PASSWORD:-admin}"
WAIT_SECONDS="${WAIT_SECONDS:-180}"

PASS=0
FAIL=0

pass() { echo "  [PASS] $1"; PASS=$((PASS + 1)); }
fail() { echo "  [FAIL] $1"; FAIL=$((FAIL + 1)); }

check() {
  # check "description" command...
  local desc="$1"; shift
  if "$@" >/dev/null 2>&1; then pass "$desc"; else fail "$desc"; fi
}

echo "== 1. Compose services"
if ! command -v docker >/dev/null 2>&1; then
  fail "docker is installed"
  echo; echo "Result: $PASS passed, $FAIL failed"; exit 1
fi
check "docker daemon is reachable" docker info
check "docker-compose.yml is valid" docker compose config --quiet
check "postgres container is running" \
  bash -c '[ "$(docker compose ps --status running --services | grep -x postgres)" = postgres ]'
check "keycloak container is running" \
  bash -c '[ "$(docker compose ps --status running --services | grep -x keycloak)" = keycloak ]'

echo "== 2. PostgreSQL"
check "postgres health status is healthy" \
  bash -c '[ "$(docker inspect -f "{{.State.Health.Status}}" "$(docker compose ps -q postgres)" 2>/dev/null)" = healthy ]'
check "postgres accepts queries as the keycloak user" \
  docker compose exec -T postgres psql -U keycloak -d keycloak -tAc "SELECT 1"
schema_out="$(docker compose exec -T postgres psql -U keycloak -d keycloak -tAc "SELECT to_regclass('public.user_entity')" 2>/dev/null | tr -d '[:space:]')"
if [ "$schema_out" = "user_entity" ]; then
  pass "keycloak schema exists (user_entity table)"
else
  fail "keycloak schema exists (user_entity table)"
fi

echo "== 3. Keycloak HTTP (waiting up to ${WAIT_SECONDS}s for ${KC_URL})"
deadline=$((SECONDS + WAIT_SECONDS))
until curl -fsS -o /dev/null "$KC_URL/" 2>/dev/null || [ $SECONDS -ge $deadline ]; do
  sleep 3
done
check "Keycloak root responds over HTTP" curl -fsS -o /dev/null "$KC_URL/"

echo "== 4. Keycloak OIDC discovery"
DISCOVERY_URL="$KC_URL/realms/master/.well-known/openid-configuration"
check "master realm discovery document is served" curl -fsS -o /dev/null "$DISCOVERY_URL"

echo "== 5. Admin login"
TOKEN_JSON="$(curl -fsS -X POST "$KC_URL/realms/master/protocol/openid-connect/token" \
  -d grant_type=password \
  -d client_id=admin-cli \
  --data-urlencode "username=$KC_ADMIN_USER" \
  --data-urlencode "password=$KC_ADMIN_PASSWORD" 2>/dev/null)"
if echo "$TOKEN_JSON" | grep -q '"access_token"'; then
  pass "admin '$KC_ADMIN_USER' obtained an access token"
  ACCESS_TOKEN="$(echo "$TOKEN_JSON" | sed -n 's/.*"access_token":"\([^"]*\)".*/\1/p')"
  check "admin REST API accepts the token (lists realms)" \
    bash -c "curl -fsS -H 'Authorization: Bearer $ACCESS_TOKEN' '$KC_URL/admin/realms' | grep -q '\"realm\"'"
else
  fail "admin '$KC_ADMIN_USER' obtained an access token"
fi

echo
echo "Result: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
