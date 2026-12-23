# Homelab-IaC

A Docker Compose stack for local data and infrastructure services. Compose 2.20 or later is required because the root [compose.yaml](compose.yaml) includes the component files.

## Services

| Service | Purpose | Access |
| --- | --- | --- |
| Airflow 3.4.0 | DAG scheduling with CeleryExecutor | [http://airflow.localhost:8081](http://airflow.localhost:8081) |
| PostgreSQL 18.7 | Shared Airflow and application database | `127.0.0.1:5432` |
| pgAdmin 9.19.0 | PostgreSQL administration | [http://pgadmin.localhost:8081](http://pgadmin.localhost:8081) |
| Redis 8.12.2 | Airflow Celery broker and N8n queue broker | Shared network only |
| SeaweedFS 4.57 | Single-node S3-compatible object storage | `127.0.0.1:8333` |
| Qdrant 1.20.3 | Vector database | `127.0.0.1:6333` (REST), `127.0.0.1:6334` (gRPC) |
| N8n 2.50.18 | Workflow automation | [http://n8n.localhost:8081](http://n8n.localhost:8081) |
| Nginx 1.29 | Localhost proxy for Airflow, pgAdmin, and N8n | `127.0.0.1:8081` |

All component services join the `homelab_network` Docker network. PostgreSQL, Redis, SeaweedFS, and Qdrant are bound to `127.0.0.1` unless a host port or proxy route is added in Compose.

## Prerequisites

- Docker Engine with Docker Compose 2.20+
- Docker Desktop or an equivalent Docker daemon
- Python 3 for generating the optional secrets used below
- Compose commands run from the repository root

Place Airflow DAGs in `airflow/dags/`. That directory is bind-mounted into the scheduler, DAG processor, worker, and API server.

## Initial setup

1. Copy the environment template:

   ```bash
   cp .env.example .env
   ```

2. Replace every `replace_with_*` value in `.env`.

   | Variable | Purpose |
   | --- | --- |
   | `POSTGRES_USER` | PostgreSQL bootstrap administrator |
   | `POSTGRES_PASSWORD` | PostgreSQL bootstrap administrator password |
   | `PGADMIN_DEFAULT_EMAIL` | pgAdmin login email |
   | `PGADMIN_DEFAULT_PASSWORD` | pgAdmin login password |
   | `REDIS_PASSWORD` | Redis authentication password |
   | `QDRANT_API_KEY` | Qdrant REST and gRPC API key |
   | `AIRFLOW_DB_USER` | PostgreSQL account used by Airflow |
   | `AIRFLOW_DB_NAME` | PostgreSQL database used by Airflow |
   | `AIRFLOW_DB_PASSWORD` | Airflow database password; use letters and numbers only because it is embedded in SQLAlchemy URLs |
   | `AIRFLOW__CORE__FERNET_KEY` | Stable Fernet key used to encrypt Airflow connections and variables |
   | `AIRFLOW__API_AUTH__JWT_SECRET` | Stable JWT signing secret |
   | `AIRFLOW_ADMIN_USER` | Initial Airflow administrator username |
   | `AIRFLOW_ADMIN_PASSWORD` | Initial Airflow administrator password |
   | `N8N_DB_USER` | PostgreSQL role used by N8n |
   | `N8N_DB_PASSWORD` | PostgreSQL password used by N8n |
   | `N8N_DB_NAME` | Dedicated PostgreSQL database used by N8n |
   | `N8N_ENCRYPTION_KEY` | Stable key used by N8n to encrypt stored credentials |
   | `N8N_HOST` | External N8n hostname (`n8n.localhost` in the default local setup) |
   | `N8N_PROTOCOL` | External N8n protocol (`http` in the default local setup) |
   | `TZ` | Container timezone |

3. Generate stable Airflow secrets.

   ```bash
   python -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"
   ```

   ```bash
   python -c "import secrets; print(secrets.token_hex(32))"
   ```

   Add the first value to `AIRFLOW__CORE__FERNET_KEY` and the second to `AIRFLOW__API_AUTH__JWT_SECRET`.

4. Create the SeaweedFS credentials file:

   ```bash
   mkdir -p seaweedfs/secrets
   python -c 'import json, pathlib, secrets; p=pathlib.Path("seaweedfs/secrets/s3.json"); p.write_text(json.dumps({"identities":[{"name":"admin","credentials":[{"accessKey":secrets.token_hex(12),"secretKey":secrets.token_hex(24)}],"actions":["Admin","Read","List","Tagging","Write"]}]}, indent=2), encoding="utf-8")'
   ```

   Back up `seaweedfs/secrets/s3.json` and do not regenerate it on restart. The file is ignored by Git and must remain readable by the SeaweedFS container.

## Start the stack

```bash
docker compose up -d --build
```

Check startup and health:

```bash
docker compose ps
docker compose logs --tail=100
```

Use `docker compose logs <service-name>` to inspect one component, for example:

```bash
docker compose logs airflow-scheduler
docker compose logs postgresql_server
docker compose logs seaweedfs_storage_server
```

## Access

- Airflow: [http://airflow.localhost:8081](http://airflow.localhost:8081)
- pgAdmin: [http://pgadmin.localhost:8081](http://pgadmin.localhost:8081)
- N8n: [http://n8n.localhost:8081](http://n8n.localhost:8081)
- PostgreSQL host: `127.0.0.1:5432`
- SeaweedFS S3 host endpoint: `127.0.0.1:8333`
- SeaweedFS container endpoint: `http://seaweedfs_storage_server:8333`
- Qdrant REST endpoint: `http://127.0.0.1:6333`
- Qdrant gRPC endpoint: `127.0.0.1:6334`

From Airflow containers, use `http://seaweedfs_storage_server:8333` and the access key and secret in `seaweedfs/secrets/s3.json`.

## PostgreSQL vector extensions

The custom PostgreSQL image builds pgvector, pgvectorscale, and Timescale's
`pg_vectorsearch` for PostgreSQL 18. On a fresh database volume, the init
script enables all three in the database selected by `POSTGRES_DB` (currently
`postgres`). To enable them in another database, connect to that database and
run:

```sql
CREATE EXTENSION IF NOT EXISTS vector;
CREATE EXTENSION IF NOT EXISTS vectorscale CASCADE;
CREATE EXTENSION IF NOT EXISTS pg_vectorsearch;
```

Initialization scripts only run when PostgreSQL creates a new data directory.
For an existing volume, run the SQL above in each database where you want these
extensions. `pg_vectorsearch` is alpha software; review its upgrade notes and
rebuild its indexes when required before using it with important data.

## Persistent data

| Data | Docker volume |
| --- | --- |
| PostgreSQL | `homelab-postgresql_postgresql-data` |
| pgAdmin | `homelab-pgadmin_pgadmin-data` (external) |
| Airflow logs | `homelab_airflow-logs` |
| SeaweedFS | `homelab_seaweedfs-data` |
| Qdrant | `homelab-qdrant-storage` |
| N8n | `homelab-n8n-data` |

N8n runs in queue mode with one main instance and one worker. Scale additional workers with
`docker compose up -d --scale n8n-worker=3`. Redis is the shared job queue broker;
workflow data remains in PostgreSQL and both N8n instances must use the same encryption key.

PostgreSQL data uses `/var/lib/postgresql`. PostgreSQL 18 does not perform an in-place migration of older PostgreSQL data directories.

Back up the database and both application volumes before changing PostgreSQL or container versions. Back up `homelab_seaweedfs-data` separately, including filer metadata.

Do not run `docker compose down -v` or `docker volume prune` when retaining data.

## Maintenance

```bash
# Recreate containers after Compose or environment changes
docker compose up -d --build

# Restart one service
docker compose restart airflow-worker

# Stop all containers without removing volumes
docker compose down

# Rebuild and recreate the Airflow image
docker compose build airflow-apiserver
docker compose up -d --build

# Inspect resolved configuration
docker compose config
```

Initialization credentials are not reapplied to an existing database or account:

- Changing `POSTGRES_*` values does not change an initialized PostgreSQL administrator password.
- Changing `AIRFLOW_ADMIN_*` values does not change an existing Airflow account password.
- Keep `AIRFLOW__CORE__FERNET_KEY` and `AIRFLOW__API_AUTH__JWT_SECRET` unchanged to preserve existing encrypted values and authentication compatibility.
- Keep `N8N_ENCRYPTION_KEY` unchanged to preserve access to credentials stored by N8n.
- The existing PostgreSQL data directory is not modified automatically for N8n. Provision the role and database once before starting N8n:

  ```bash
  docker compose exec -T postgresql_server sh -lc 'psql -v ON_ERROR_STOP=1 --username "$POSTGRES_USER" --dbname postgres \
    --set=n8n_user="$N8N_DB_USER" --set=n8n_password="$N8N_DB_PASSWORD" --set=n8n_db="$N8N_DB_NAME"' <<'SQL'
  SELECT format('CREATE ROLE %I LOGIN PASSWORD %L', :'n8n_user', :'n8n_password')
  WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = :'n8n_user') \gexec
  SELECT format('ALTER ROLE %I LOGIN PASSWORD %L', :'n8n_user', :'n8n_password')
  WHERE EXISTS (SELECT FROM pg_roles WHERE rolname = :'n8n_user') \gexec
  SELECT format('CREATE DATABASE %I OWNER %I', :'n8n_db', :'n8n_user')
  WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = :'n8n_db') \gexec
  SQL
  ```

## SeaweedFS security

SeaweedFS uses one node with no replication or automatic backup. Host access is bound to `127.0.0.1:8333`, but some internal APIs on `homelab_network` do not require S3 authentication.

Keep `homelab_network` restricted to trusted containers and hosts. Add network isolation or TLS before exposing SeaweedFS beyond this local setup.

## Troubleshooting

- **Compose reports missing variables:** Copy `.env.example` to `.env`, fill every placeholder, and run `docker compose config` to catch unresolved values.
- **SeaweedFS cannot start:** Verify that `seaweedfs/secrets/s3.json` exists and contains valid JSON identities and credentials.
- **PostgreSQL or Redis is unavailable:** Check `docker compose ps`; wait for the `healthy` state and inspect `postgresql_server` or `redis_cache_server` logs.
- **Airflow waits for initialization:** Check `airflow-init`, then inspect PostgreSQL and Redis startup order with `docker compose ps` and `docker compose logs`.
- **pgAdmin cannot find PostgreSQL:** Confirm [postgres/servers.json](postgres/servers.json) uses `postgresql_server` and sign in with `PGADMIN_DEFAULT_EMAIL` and `PGADMIN_DEFAULT_PASSWORD`.
- **A web route returns 404:** Use `http://airflow.localhost:8081` or `http://pgadmin.localhost:8081`; the Nginx default server rejects unknown host names.
