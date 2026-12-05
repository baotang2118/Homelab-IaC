# Homelab-IaC
Homelab

## Suricata

The Suricata Compose stack runs Airflow with CeleryExecutor, PostgreSQL for
metadata and task results, and Redis as the broker. All services share the
Docker network named `suricata network`. The Airflow image installs `dlt`,
`dbt-postgres` (including dbt Core), `polars`, and `polars-ta` for workers and
other Airflow services. `polars-ta` is installed from PyPI; an alternative is
[`polars-talib`](https://pypi.org/project/polars-talib/).

`compose.yaml` includes `compose.airflow.yaml`, which contains the Airflow
services. Run Compose commands from `suricata/` as usual; Docker Compose
2.20.0 or later is required for `include`.

From `suricata/`, create a private `.env` file containing:

```dotenv
POSTGRES_PASSWORD=replace_with_a_random_alphanumeric_password
REDIS_PASSWORD=replace_with_a_random_alphanumeric_password
AIRFLOW_FERNET_KEY=replace_with_a_generated_fernet_key
AIRFLOW_JWT_SECRET=replace_with_a_random_secret
AIRFLOW_ADMIN_USER=admin
AIRFLOW_ADMIN_PASSWORD=replace_with_a_random_password
```

Use alphanumeric database and Redis passwords because they are embedded in
connection URLs. Redis requires the password for every connection. Generate a Fernet key with
`python3 -c 'import base64, os; print(base64.urlsafe_b64encode(os.urandom(32)).decode())'`
and a JWT secret with `openssl rand -hex 32`. Keep these values stable across
restarts, and protect the file with `chmod 600 .env`.

Create `dags/` in `suricata/` and place DAGs there. Set up SeaweedFS as
described below, then run `docker compose up -d --build`. The Airflow UI is available at
`http://localhost:8080`. PostgreSQL and Redis are not published to the host.
The administrator is created on initialization; changing the environment
password later does not reset an existing account.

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

S3 is available at `http://seaweedfs:8333` from the Suricata network and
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

## Hermes agent

From `hermes-agent/`, create a private `.env` file with `POSTGRES_PASSWORD` and
optionally `POSTGRES_USER` and `POSTGRES_DB` (both default to `hermes`).
Run `docker compose up -d --build`. PostgreSQL is available on
`localhost:5433`. The image builds pgvector from its tagged source against the
official PostgreSQL image and enables the `vector` extension in the initial
database. Initialization scripts run only on a new data volume; for an
existing database, enable it with `CREATE EXTENSION IF NOT EXISTS vector;`.

Both stacks persist PostgreSQL data in Docker volumes. Stop them with
`docker compose down`; adding `-v` also deletes their data.

## PostgreSQL page size

The stock PostgreSQL images use an 8 KiB database page size. PostgreSQL's
compile-time `--with-blocksize` accepts only 1, 2, 4, 8, 16, or 32 KiB, so a
128 KiB PostgreSQL page size is not supported. If “max page size: 128” refers
to a different limit, such as application query pagination, that must be
configured in the application instead.
