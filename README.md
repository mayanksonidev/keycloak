# keycloak

Keycloak 26.8.3 backed by PostgreSQL 16, run with Docker Compose. Data lives in the `pgdata` volume, so it survives `docker compose down`.

## Run it

```bash
docker compose up -d
docker compose logs -f keycloak   # wait for "started" on port 8080
```

Open http://localhost:8080 and log in with `admin` / `admin`.

## Stop it

```bash
docker compose down      # stops containers, keeps data
docker compose down -v   # stops containers AND deletes the data volume
```

> The passwords in `docker-compose.yml` are for local demos only. Change them before using this anywhere real.
