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

Both `suricata` and `hermes-agent` share the PostgreSQL image (`homelab-postgres-pgvector:16`) built from `postgres/Dockerfile`. Both Compose services set `max_locks_per_transaction=128` at server startup, including when reusing an existing data volume. The image builds `pgvector` (`v0.8.1`) from source against `postgres:16-bookworm`, preloads `pg_stat_statements` via `shared_preload_libraries` in `postgresql.conf.sample`, and enables `vector` alongside all available built-in PostgreSQL 16 `contrib` extensions in the initial database via `postgres/init.sql`. Initialization scripts and `postgresql.conf.sample` defaults apply only on a new data volume; for an existing database, configure `shared_preload_libraries` if needed and enable extensions with `CREATE EXTENSION IF NOT EXISTS <name>;`.

The image also installs the following external extensions and tools **without enabling them by default** (none are preloaded in `shared_preload_libraries` or created in `postgres/init.sql`):

* **Performance, maintenance & scheduling**:
  * `pg_cron` *(requires `shared_preload_libraries`)* — in-database cron job scheduler
  * `pg_partman` — automated time/serial table partition management
  * `pg_repack` — online table and index bloat removal without exclusive locks
  * `pg_stat_monitor` *(requires `shared_preload_libraries`)* — Percona query statistics with time-buckets and histograms
  * `pg_stat_kcache` *(requires `shared_preload_libraries`)* — per-query OS CPU and disk I/O statistics
  * `pg_squeeze` *(requires `shared_preload_libraries` and `wal_level = logical`)* — automatic server-side online table bloat cleanup
  * `pg_ivm` — immediate Incremental View Maintenance for materialized views
  * `pg_background` — execute SQL asynchronously in background workers
  * `pg_jobmon` *(requires `dblink`)* — autonomous job logging and monitoring
  * `pg_profile` *(requires `dblink` and `pg_stat_statements`)* — historical AWR-style workload performance reports
  * `hypopg` — hypothetical indexes for query planning and `EXPLAIN` tuning
  * `pg_timetable` *(standalone Go CLI binary, not a SQL extension)* — advanced database-driven job scheduler
* **AI, time-series, search, graph & distributed scaling**:
  * `timescaledb` *(requires `shared_preload_libraries`)* — time-series hypertables, continuous aggregates, and compression
  * `citus` *(requires `shared_preload_libraries`)* — distributed horizontal sharding across PostgreSQL nodes
  * `pg_search` *(requires `shared_preload_libraries`)* — ParadeDB BM25 full-text search and Tantivy indexing
  * `rum` — RUM inverted index for fast ranked full-text search
  * `age` *(Apache AGE; `shared_preload_libraries` optional)* — graph database with openCypher queries
* **Geospatial & routing**:
  * `postgis`, `postgis_topology`, `postgis_raster`, `postgis_tiger_geocoder`, `address_standardizer` — GIS data types, spatial indexing, and geocoding
  * `pgrouting` — geospatial network and shortest-path routing on PostGIS
* **Security, auditing & secrets**:
  * `pgaudit` *(requires `shared_preload_libraries`)* — session and object audit logging
  * `pg_auth_mon` *(requires `shared_preload_libraries`)* — tracks successful and failed authentication attempts
  * `pgsodium` — modern cryptography via `libsodium`
  * `pgjwt` *(requires `pgcrypto`)* — JSON Web Token signing and verification in SQL
* **Connectivity, queues, APIs & Foreign Data Wrappers**:
  * `pgmq` — AWS SQS-style lightweight message queue inside PostgreSQL
  * `http` — synchronous HTTP/REST requests from SQL
  * `pg_net` *(requires `shared_preload_libraries`)* — asynchronous HTTP/HTTPS requests from SQL
  * `pg_graphql` — auto-generated GraphQL API over PostgreSQL schemas
  * `mysql_fdw` — Foreign Data Wrapper for MySQL/MariaDB
  * `tds_fdw` — Foreign Data Wrapper for Microsoft SQL Server / Sybase
  * `sqlite_fdw` — Foreign Data Wrapper for SQLite files
  * `redis_fdw` — Foreign Data Wrapper for Redis
* **Data types, identifiers & versioning**:
  * `ip4r` — IPv4/IPv6 address and CIDR range types with GiST indexing
  * `hll` — HyperLogLog approximate distinct-count structures
  * `prefix` — prefix-range matching data type (routing/telephony)
  * `periods` — SQL:2011 temporal periods and system-versioned tables
  * `temporal_tables` — trigger-based table history and versioning
  * `pg_uuidv7` — time-ordered UUIDv7 generation
  * `pg_hashids` — short unique YouTube-like IDs from integers
* **Replication & high availability**:
  * `pglogical` *(requires `shared_preload_libraries` and `wal_level = logical`)* — logical publish-subscribe replication
  * `repmgr` *(requires `shared_preload_libraries`)* — replication management and failover suite
  * `pgautofailover` (`pg_auto_failover` + `pg-auto-failover-cli`) — automated HA and failover monitoring
* **Additional procedural languages**:
  * `plpython3u` (+ `hstore_plpython3u`, `jsonb_plpython3u`, `ltree_plpython3u`) — Python 3 procedural language
  * `plperl` / `plperlu` (+ `bool_plperl`, `hstore_plperl`, `jsonb_plperl`) — Perl procedural language
  * `pltcl` / `pltclu` — Tcl procedural language
  * `plv8` — V8 JavaScript procedural language
  * `plr` — R statistical computing procedural language
  * `plsh` — shell script procedural language

Both stacks persist PostgreSQL data in Docker volumes. Stop them with
`docker compose down`; adding `-v` also deletes their data.

## Hermes agent

From `hermes-agent/`, create a private `.env` file with `POSTGRES_PASSWORD` and
optionally `POSTGRES_USER` and `POSTGRES_DB` (both default to `hermes`).
Run `docker compose up -d --build`. PostgreSQL is available on
`localhost:5433`.
