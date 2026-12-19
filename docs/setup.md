# Keycloak with PostgreSQL on Docker Compose

This setup runs Keycloak 26.8.3 with PostgreSQL 16 as its database. Keycloak's data is stored in a Docker volume, so it survives container restarts and `docker compose down`.

## Files

| Path | Purpose |
| --- | --- |
| `docker-compose.yml` | Defines the `postgres` and `keycloak` services and the `pgdata` volume. |
| `scripts/test-setup.sh` | Verifies that the stack is running and that Keycloak is reachable. See [testing.md](testing.md). |
| `docs/` | This documentation. |

## Architecture

```
  browser ──http :8080──▶ keycloak ──jdbc:postgresql://postgres:5432──▶ postgres
                                                                         │
                                                           volume: pgdata (/var/lib/postgresql/data)
```

- **keycloak** runs in `start-dev` mode and connects to Postgres by its Compose service name, `postgres`. Inside a container, `localhost` refers to that container itself, so it cannot be used here.
- **postgres** has a healthcheck (`pg_isready`). Keycloak has `depends_on: condition: service_healthy`, so it starts only after Postgres accepts connections.
- **pgdata** is a named volume. It holds the database files and persists independently of the containers.

## Prerequisites

- Docker Desktop, or Docker Engine with the Compose v2 plugin
- Ports `8080` free on the host

## Start

```bash
docker compose up -d
docker compose logs -f keycloak
```

Wait for Keycloak to report that it has started and is listening on port 8080. The first start is slower because Keycloak creates its tables in Postgres.

Then open http://localhost:8080 and sign in with:

- Username: `admin`
- Password: `admin`

Keycloak will recommend creating a permanent admin account. For anything beyond a local demo, do so.

## Stop

| Command | Containers | Data in `pgdata` |
| --- | --- | --- |
| `docker compose down` | removed | **kept** |
| `docker compose down -v` | removed | **deleted** |

Use `down -v` only when you want a fresh Keycloak instance. After it runs, the realms and users you created are gone.

## Configuration

All settings are in `docker-compose.yml`.

| Variable | Service | Meaning |
| --- | --- | --- |
| `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` | postgres | Database, user, and password created on the first start. |
| `KC_DB` | keycloak | Database vendor. Set to `postgres`. |
| `KC_DB_URL` | keycloak | JDBC URL. The host must be `postgres`. |
| `KC_DB_USERNAME`, `KC_DB_PASSWORD` | keycloak | Must match the Postgres user and password. |
| `KC_BOOTSTRAP_ADMIN_USERNAME`, `KC_BOOTSTRAP_ADMIN_PASSWORD` | keycloak | Admin account created on the first start (Keycloak 26+). |

The passwords are `change-me` and `admin`. They are for local demos only.

## Known pitfalls

1. **Keycloak cannot connect to the database.** Check that `KC_DB_URL` uses `postgres` as the host, not `localhost`.
2. **Changing `POSTGRES_PASSWORD` has no effect.** Postgres reads it only when the volume is empty. Either change the password inside the database, or run `docker compose down -v` in development to start fresh.
3. **Port 8080 is already in use.** Change the host side of the mapping to `"8081:8080"` and open http://localhost:8081.
4. **Keycloak restarts on a slow machine.** Raise `retries` or `interval` in the Postgres healthcheck.

## Before production

`start-dev` is not for production. Before deploying this setup:

- Use `start` instead of `start-dev`, with a real `KC_HOSTNAME` and TLS, or a reverse proxy in front.
- Move passwords out of `docker-compose.yml`, into an `.env` file or a secrets manager.
- Pin image versions (already done here for Keycloak) and do not expose Postgres publicly.
- Back up the `pgdata` volume, for example with `pg_dump`.
- Enable health endpoints with `KC_HEALTH_ENABLED=true`. They are served on the management port (9000 in recent versions).
