# Homelab-IaC
Homelab

## Suricata

The Suricata Compose stack runs Airflow with CeleryExecutor, PostgreSQL for
metadata and task results, and Redis as the broker. All services share the
Docker network named `suricata network`. The Airflow image installs `dlt`,
`dbt-postgres` (including dbt Core), `polars`, and `polars-ta` for workers and
other Airflow services. `polars-ta` is installed from PyPI; an alternative is
[`polars-talib`](https://pypi.org/project/polars-talib/).

From `suricata/`, create a private `.env` file containing:

```dotenv
POSTGRES_PASSWORD=replace_with_a_random_alphanumeric_password
AIRFLOW_FERNET_KEY=replace_with_a_generated_fernet_key
AIRFLOW_JWT_SECRET=replace_with_a_random_secret
AIRFLOW_ADMIN_USER=admin
AIRFLOW_ADMIN_PASSWORD=replace_with_a_random_password
```

Use an alphanumeric database password because it is embedded in a connection
URL. Generate a Fernet key with
`python3 -c 'import base64, os; print(base64.urlsafe_b64encode(os.urandom(32)).decode())'`
and a JWT secret with `openssl rand -hex 32`. Keep these values stable across
restarts, and protect the file with `chmod 600 .env`.

Create `dags/` in `suricata/` and place DAGs there, then run
`docker compose up -d --build`. The Airflow UI is available at
`http://localhost:8080`. PostgreSQL and Redis are not published to the host.
The administrator is created on initialization; changing the environment
password later does not reset an existing account.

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
