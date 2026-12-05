# Homelab-IaC
Homelab

## Suricata

The Suricata Compose stack runs Airflow with CeleryExecutor, PostgreSQL for
metadata and task results, and Redis as the broker. pgAdmin 4 and Nginx run
from their own Compose files and connect to the project networks. PostgreSQL
uses a project admin account for initialization and a separate, non-superuser
Airflow account for Airflow's database. The Airflow image installs `dlt`,
`dbt-postgres` (including dbt Core), `polars`, and `polars-ta` for workers and
other Airflow services. `polars-ta` is installed from PyPI; an alternative is
[`polars-talib`](https://pypi.org/project/polars-talib/).

`compose.yaml` includes `compose.airflow.yaml`, which contains the Airflow
services. Run Compose commands from `suricata/` as usual; Docker Compose
2.20.0 or later is required for `include`.

From `suricata/`, create a private `.env` file containing:

```dotenv
POSTGRES_ADMIN_PASSWORD=replace_with_a_random_password
AIRFLOW_DB_PASSWORD=replace_with_a_random_alphanumeric_password
REDIS_PASSWORD=replace_with_a_random_alphanumeric_password
AIRFLOW_FERNET_KEY=replace_with_a_generated_fernet_key
AIRFLOW_JWT_SECRET=replace_with_a_random_secret
AIRFLOW_ADMIN_USER=admin
AIRFLOW_ADMIN_PASSWORD=replace_with_a_random_password
PGADMIN_DEFAULT_EMAIL=admin@example.com
PGADMIN_DEFAULT_PASSWORD=replace_with_a_random_password
```

The database usernames and names default to `suricata_admin`/`postgres` for
the PostgreSQL admin and `airflow`/`airflow` for Airflow; they can be overridden
with `POSTGRES_ADMIN_USER`, `POSTGRES_ADMIN_DB`, `AIRFLOW_DB_USER`, and
`AIRFLOW_DB_NAME`. Use an alphanumeric Airflow database password because it is
embedded in connection URLs. Redis requires the password for every connection.
The database initialization script runs only when `postgres-data` is empty;
changing these settings does not reinitialize an existing database volume.
Generate a Fernet key with
`python3 -c 'import base64, os; print(base64.urlsafe_b64encode(os.urandom(32)).decode())'`
and a JWT secret with `openssl rand -hex 32`. Keep these values stable across
restarts, and protect the file with `chmod 600 .env`.

Create `dags/` in `suricata/` and place DAGs there. Set up SeaweedFS as
described below. Since the standalone pgAdmin and Nginx stacks use external
Docker networks, start Hermes and Suricata first, then start pgAdmin and Nginx:

```sh
cd ../hermes-agent
docker compose up -d --build
cd ../suricata
docker compose up -d --build
docker compose -f compose.pgadmin.yaml up -d
docker compose -f compose.nginx.yaml up -d
```

Nginx is available at `http://airflow.localhost:8081` for Airflow and
`http://pgadmin.localhost:8081` for pgAdmin. It binds to localhost only. pgAdmin
pre-registers both PostgreSQL servers; enter each database password when
connecting (`SURICATA_POSTGRES_PASSWORD` or
`HERMES_AGENT_POSTGRES_PASSWORD`). The pgAdmin login uses
`PGADMIN_DEFAULT_EMAIL` and `PGADMIN_DEFAULT_PASSWORD`. PostgreSQL and Redis
are not published beyond their existing loopback bindings. The Airflow
administrator is created on initialization; changing its environment password
later does not reset an existing account.

The Airflow scheduler, DAG processor, worker, triggerer, and API server have
container health checks. View their status with `docker compose ps`; an unhealthy
status alone does not trigger a restart under Docker Compose.

### SeaweedFS

The stack includes a single-node SeaweedFS master, volume server, filer, and
authenticated S3-compatible endpoint. Before starting or updating the stack,
create its S3 credentials from `suricata/`:

```sh
mkdir -p seaweedfs-secrets
chmod 700 seaweedfs-secrets
python3 -c 'import json, secrets; json.dump({"identities": [{"name": "admin", "credentials": [{"accessKey": secrets.token_hex(12), "secretKey": secrets.token_hex(24)}], "actions": ["Admin", "Read", "List", "Tagging", "Write"]}]}, open("seaweedfs-secrets/s3.json", "x"))'
chmod 644 seaweedfs-secrets/s3.json
```

The file is ignored by Git. Its enclosing directory restricts host access;
the file must be readable by the image's non-root user (UID 1000). Keep the
credentials and the directory private, back them up securely, and do not
regenerate them on each restart.

S3 is available at `http://seaweedfs:8333` from the suricata_network and
`http://localhost:8333` from the host. For example, with the AWS CLI installed
on the host:

```sh
export AWS_ACCESS_KEY_ID=$(python3 -c 'import json; print(json.load(open("seaweedfs-secrets/s3.json"))["identities"][0]["credentials"][0]["accessKey"])')
export AWS_SECRET_ACCESS_KEY=$(python3 -c 'import json; print(json.load(open("seaweedfs-secrets/s3.json"))["identities"][0]["credentials"][0]["secretKey"])')
export AWS_DEFAULT_REGION=us-east-1
aws --endpoint-url http://localhost:8333 s3 mb s3://suricata
```

Configure S3 clients in Airflow with the internal endpoint and the same
credentials. This is a single-node installation with no replication or
automatic backups. Back up the `seaweedfs-data` volume, including filer
metadata, and the credentials. S3 uses HTTP, and SeaweedFS internal APIs are
accessible to containers on the shared network without S3 authentication;
use only a trusted network and add TLS and isolation before remote access.
`docker compose down -v` deletes the SeaweedFS data as well as database data.

## PostgreSQL

Both `suricata` and `hermes-agent` build the same minimal PostgreSQL 18 image
from `postgres/Dockerfile`, based on the official `postgres:18-bookworm` image.
No third-party extensions are installed; add only the extensions you need
later. The image retains PostgreSQL's bundled `pg_stat_statements` preload.
Both Compose services set `max_locks_per_transaction` at server startup.

This configuration is for a **fresh PostgreSQL 18 cluster**, not an in-place
upgrade. PostgreSQL 18 uses `/var/lib/postgresql` as the volume mount point;
existing PostgreSQL 16 data remains at the volume root and is not automatically
migrated. The old data is left in the named volume, while PostgreSQL 18
initializes a separate cluster under its version-specific directory. Keep a
backup before changing deployments, and do not use `docker compose down -v` if
you need to retain the old volume.

Both stacks persist PostgreSQL data in Docker volumes. Stop them with
`docker compose down`; adding `-v` also deletes their data.

## Hermes agent

From `hermes-agent/`, create a private `.env` file with `POSTGRES_PASSWORD` and
optionally `POSTGRES_USER` and `POSTGRES_DB` (both default to `hermes`).
Run `docker compose up -d --build`. PostgreSQL is available on
`localhost:5433`.
