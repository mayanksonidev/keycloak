# Testing the setup

`scripts/test-setup.sh` checks that the Compose stack is working and that Keycloak can be reached and used. Run it after `docker compose up -d`.

```bash
./scripts/test-setup.sh
```

The script must be run with the stack already up. It does not start or stop containers.

## What it checks

| Section | Check | Failure usually means |
| --- | --- | --- |
| 1. Compose services | Docker is reachable | Docker Desktop is not running |
| | `docker-compose.yml` is valid | YAML syntax error |
| | `postgres` and `keycloak` containers are running | Stack not started, or a container crashed (`docker compose logs`) |
| 2. PostgreSQL | Postgres healthcheck reports `healthy` | Database still starting or failing to initialize |
| | The `keycloak` user can run a query | Wrong `POSTGRES_USER` or `POSTGRES_PASSWORD` |
| | `user_entity` table exists | Keycloak has not finished its first start, or cannot reach the database |
| 3. Keycloak HTTP | `http://localhost:8080/` responds | Keycloak still starting (the script waits up to 180 s), or port 8080 is taken |
| 4. OIDC discovery | `/realms/master/.well-known/openid-configuration` is served | Keycloak started but is not serving the master realm |
| 5. Admin login | `admin` gets a token from `admin-cli` | Wrong bootstrap admin credentials |
| | The admin REST API accepts the token | Token is valid but the admin API is blocked |

Exit code is `0` when every check passes and `1` otherwise.

## Configuration

Defaults match `docker-compose.yml`. Override them with environment variables:

| Variable | Default | Purpose |
| --- | --- | --- |
| `KC_URL` | `http://localhost:8080` | Keycloak base URL |
| `KC_ADMIN_USER` | `admin` | Admin username to test |
| `KC_ADMIN_PASSWORD` | `admin` | Admin password to test |
| `WAIT_SECONDS` | `180` | How long to wait for Keycloak to answer HTTP |

Example for a Keycloak on another port:

```bash
KC_URL=http://localhost:8081 ./scripts/test-setup.sh
```

## Reading the output

```
== 3. Keycloak HTTP (waiting up to 180s for http://localhost:8080)
  [PASS] Keycloak root responds over HTTP
...
Result: 11 passed, 0 failed
```

Each `[FAIL]` line names the check that failed. Start with that section, then look at `docker compose logs keycloak` and `docker compose logs postgres`.

## Manual checks

If you want to test by hand:

```bash
# Database is reachable and has Keycloak's schema
docker compose exec postgres psql -U keycloak -d keycloak -c "SELECT count(*) FROM user_entity;"

# Keycloak's discovery document
curl -s http://localhost:8080/realms/master/.well-known/openid-configuration | head -c 300
```
