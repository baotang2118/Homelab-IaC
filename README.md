# Homelab-IaC

## Stack

The root `compose.yaml` includes the Compose files in `airflow/`, `postgres/`,
`redis/`, `seaweedfs/`, and `nginx/`. Run all Compose commands from the
repository root; Docker Compose 2.20 or later is required for `include`.
Airflow uses CeleryExecutor with the shared PostgreSQL server and Redis broker.
pgAdmin is part of the PostgreSQL Compose file and registers only that server.
Nginx routes Airflow and pgAdmin on localhost. The Airflow image installs
`dlt`, `dbt-postgres`, `polars`, and `polars-ta`.

Copy `.env.example` to `.env` and set private values before starting the stack:

```sh
docker compose up -d --build
```

Keep the Airflow Fernet key and JWT secret stable across restarts. Generate a
Fernet key with
`python -c 'import base64, os; print(base64.urlsafe_b64encode(os.urandom(32)).decode())'`
and a JWT secret with `openssl rand -hex 32`. Use an alphanumeric
`AIRFLOW_DB_PASSWORD` because it is embedded in database connection URLs.
Changing PostgreSQL initialization values or the Airflow administrator password
does not update an already-initialized database or Airflow account.

Place Airflow DAGs in `airflow/dags/`. PostgreSQL and Redis bind only to
localhost; Nginx is available at `http://airflow.localhost:8081` and
`http://pgadmin.localhost:8081`.

## SeaweedFS

Create the S3 credentials file at `seaweedfs/secrets/s3.json` before starting
the stack. The ignored `seaweedfs/secrets/` directory should remain private;
back up the credentials and do not regenerate them on restart. The file must
be readable by the SeaweedFS container's non-root user.

For example, on a Unix-like host:

```sh
mkdir -p seaweedfs/secrets
chmod 700 seaweedfs/secrets
python -c 'import json, secrets; json.dump({"identities": [{"name": "admin", "credentials": [{"accessKey": secrets.token_hex(12), "secretKey": secrets.token_hex(24)}], "actions": ["Admin", "Read", "List", "Tagging", "Write"]}]}, open("seaweedfs/secrets/s3.json", "x"))'
chmod 644 seaweedfs/secrets/s3.json
```

The S3 endpoint is `http://localhost:8333` from the host and
`http://seaweedfs:8333` from containers on `suricata_network`. Configure
Airflow clients with the internal endpoint and these credentials. This is a
single-node installation without replication or automatic backups. Back up the
`suricata_seaweedfs-data` volume, including filer metadata. SeaweedFS internal
APIs are reachable on the shared Docker network without S3 authentication;
use a trusted network and add TLS/isolation before remote access.

## Persistent Data

The stack reuses the existing named volumes `suricata_postgres-data`,
`suricata_airflow-logs`, `suricata_seaweedfs-data`, and
`homelab-pgadmin_pgadmin-data`. The old Hermes PostgreSQL service is removed;
its `hermes-agent_postgres-data` Docker volume is not modified or removed.
Avoid `docker compose down -v` and `docker volume prune` when retaining data.

The PostgreSQL image uses PostgreSQL 18 and `/var/lib/postgresql`; it does not
perform an in-place migration of older data. Back up existing data before
changing deployments. The Airflow scheduler, DAG processor, worker, triggerer,
and API server have health checks; inspect status with `docker compose ps`.
