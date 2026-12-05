FROM postgres:16-bookworm

# Install runtime libraries, official TimescaleDB & Citus repos, PGDG/vendor extension
# packages, C/SQL PGXS builds, and prebuilt .deb extension packages.
# None of these external extensions are enabled in init.sql or preloaded by default.
RUN export DEBIAN_FRONTEND=noninteractive \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
        ca-certificates \
        curl \
        gnupg \
        libcurl4 \
        libsodium23 \
        libsqlite3-0 \
        libhiredis0.14 \
# TimescaleDB APT repository (time-series hypertables & compression)
    && curl -fsSL https://packagecloud.io/timescale/timescaledb/gpgkey \
        | gpg --dearmor -o /etc/apt/trusted.gpg.d/timescaledb.gpg \
    && echo "deb [signed-by=/etc/apt/trusted.gpg.d/timescaledb.gpg] https://packagecloud.io/timescale/timescaledb/debian/ bookworm main" \
        > /etc/apt/sources.list.d/timescaledb.list \
# Citus Community APT repository (distributed horizontal sharding)
    && curl -fsSL https://packagecloud.io/citusdata/community/gpgkey \
        | gpg --dearmor -o /etc/apt/trusted.gpg.d/citusdata_community.gpg \
    && echo "deb [signed-by=/etc/apt/trusted.gpg.d/citusdata_community.gpg] https://repos.citusdata.com/community/debian bookworm main" \
        > /etc/apt/sources.list.d/citusdata_community.list \
    && apt-get update \
    && apt-get install -y --no-install-recommends \
# Performance, maintenance & scheduling: pg_cron, pg_partman, pg_repack, pg_stat_kcache, hypopg
        postgresql-16-cron \
        postgresql-16-partman \
        postgresql-16-repack \
        postgresql-16-pg-stat-kcache \
        postgresql-16-hypopg \
# Time-series & distributed sharding: timescaledb, citus
        timescaledb-2-postgresql-16 \
        postgresql-16-citus-12.1 \
# Geospatial & routing: postgis (+ raster/topology/tiger_geocoder/address_standardizer), pgrouting
        postgresql-16-postgis-3 \
        postgresql-16-postgis-3-scripts \
        postgresql-16-pgrouting \
# Security & auditing: pgaudit
        postgresql-16-pgaudit \
# Connectivity, data types & search: http, ip4r, hll, rum, prefix, periods
        postgresql-16-http \
        postgresql-16-ip4r \
        postgresql-16-hll \
        postgresql-16-rum \
        postgresql-16-prefix \
        postgresql-16-periods \
# Replication & high availability: pglogical, repmgr, pg_auto_failover
        postgresql-16-pglogical \
        postgresql-16-repmgr \
        postgresql-16-auto-failover \
        pg-auto-failover-cli \
# Foreign Data Wrappers: mysql_fdw, tds_fdw
        postgresql-16-mysql-fdw \
        postgresql-16-tds-fdw \
# Additional procedural languages: plr, plsh, plv8, plpython3u, plperl, pltcl
        postgresql-16-plr \
        postgresql-16-plsh \
        postgresql-16-plv8 \
        postgresql-plpython3-16 \
        postgresql-plperl-16 \
        postgresql-pltcl-16 \
# Temporary build dependencies (purged after compilation)
    && apt-get install -y --no-install-recommends \
        git \
        build-essential \
        postgresql-server-dev-16 \
        flex \
        bison \
        libcurl4-openssl-dev \
        libsodium-dev \
        libsqlite3-dev \
        libhiredis-dev \
# pgvector: vector similarity search (IVFFlat/HNSW) for embeddings & RAG
    && git clone --branch v0.8.1 --depth 1 https://github.com/pgvector/pgvector.git /tmp/pgvector \
    && make -C /tmp/pgvector OPTFLAGS="" \
    && make -C /tmp/pgvector OPTFLAGS="" install \
# pg_stat_monitor: Percona query stats with time-buckets and histograms
    && git clone --branch 2.3.2 --depth 1 https://github.com/percona/pg_stat_monitor.git /tmp/pg_stat_monitor \
    && make -C /tmp/pg_stat_monitor USE_PGXS=1 \
    && make -C /tmp/pg_stat_monitor USE_PGXS=1 install \
# pg_squeeze: automatic server-side online bloat cleanup via logical decoding
    && git clone --branch REL1_9_6 --depth 1 https://github.com/cybertec-postgresql/pg_squeeze.git /tmp/pg_squeeze \
    && make -C /tmp/pg_squeeze \
    && make -C /tmp/pg_squeeze install \
# pg_ivm: immediate Incremental View Maintenance for materialized views
    && git clone --branch v1.17 --depth 1 https://github.com/sraoss/pg_ivm.git /tmp/pg_ivm \
    && make -C /tmp/pg_ivm \
    && make -C /tmp/pg_ivm install \
# pg_background: execute SQL asynchronously in background workers
    && git clone --branch v2.0.5 --depth 1 https://github.com/vibhorkum/pg_background.git /tmp/pg_background \
    && make -C /tmp/pg_background \
    && make -C /tmp/pg_background install \
# pg_jobmon: autonomous job logging and monitoring via dblink
    && git clone --branch v1.4.1 --depth 1 https://github.com/omniti-labs/pg_jobmon.git /tmp/pg_jobmon \
    && make -C /tmp/pg_jobmon \
    && make -C /tmp/pg_jobmon install \
# pg_profile: historical AWR-style workload and performance reports
    && curl -fsSL -o /tmp/pg_profile.tar.gz https://github.com/zubkov-andrei/pg_profile/releases/download/4.16/pg_profile--4.16.tar.gz \
    && tar --no-same-owner -xzf /tmp/pg_profile.tar.gz -C "$(pg_config --sharedir)/extension" \
# pgmq: AWS SQS-style lightweight message queue inside PostgreSQL
    && git clone --branch v1.5.0 --depth 1 https://github.com/pgmq/pgmq.git /tmp/pgmq \
    && make -C /tmp/pgmq/pgmq-extension \
    && make -C /tmp/pgmq/pgmq-extension install \
# pg_net: asynchronous HTTP/HTTPS requests from SQL
    && git clone --branch v0.14.0 --depth 1 https://github.com/supabase/pg_net.git /tmp/pg_net \
    && make -C /tmp/pg_net \
    && make -C /tmp/pg_net install \
# pgsodium: modern cryptography functions using libsodium
    && git clone --branch v3.1.11 --depth 1 https://github.com/michelp/pgsodium.git /tmp/pgsodium \
    && make -C /tmp/pgsodium \
    && make -C /tmp/pgsodium install \
# pg_uuidv7: time-ordered UUIDv7 generator
    && git clone --branch v1.7.0 --depth 1 https://github.com/fboulnois/pg_uuidv7.git /tmp/pg_uuidv7 \
    && make -C /tmp/pg_uuidv7 \
    && make -C /tmp/pg_uuidv7 install \
# pg_hashids: short unique YouTube-like IDs from integers
    && git clone --branch v1.3 --depth 1 https://github.com/iCyberon/pg_hashids.git /tmp/pg_hashids \
    && make -C /tmp/pg_hashids USE_PGXS=1 \
    && make -C /tmp/pg_hashids USE_PGXS=1 install \
# pgjwt: JSON Web Token signing and verification in SQL
    && git clone --depth 1 https://github.com/michelp/pgjwt.git /tmp/pgjwt \
    && make -C /tmp/pgjwt \
    && make -C /tmp/pgjwt install \
# age: Apache AGE graph database (openCypher queries)
    && git clone --branch PG16/v1.5.0-rc0 --depth 1 https://github.com/apache/age.git /tmp/age \
    && make -C /tmp/age \
    && make -C /tmp/age install \
# sqlite_fdw: Foreign Data Wrapper for SQLite files
    && git clone --branch v2.5.0 --depth 1 https://github.com/pgspider/sqlite_fdw.git /tmp/sqlite_fdw \
    && make -C /tmp/sqlite_fdw USE_PGXS=1 \
    && make -C /tmp/sqlite_fdw USE_PGXS=1 install \
# redis_fdw: Foreign Data Wrapper for Redis
    && git clone --branch REL_16_STABLE --depth 1 https://github.com/pg-redis-fdw/redis_fdw.git /tmp/redis_fdw \
    && make -C /tmp/redis_fdw USE_PGXS=1 \
    && make -C /tmp/redis_fdw USE_PGXS=1 install \
# temporal_tables: trigger-based table history and versioning
    && git clone --branch v1.2.2 --depth 1 https://github.com/arkhipov/temporal_tables.git /tmp/temporal_tables \
    && make -C /tmp/temporal_tables \
    && make -C /tmp/temporal_tables install \
# pg_auth_mon: tracks successful and failed authentication attempts
    && git clone --depth 1 https://github.com/RafiaSabih/pg_auth_mon.git /tmp/pg_auth_mon \
    && make -C /tmp/pg_auth_mon \
    && make -C /tmp/pg_auth_mon install \
# Architecture-specific prebuilt .deb packages (pg_timetable, pg_graphql, pg_search)
    && ARCH="$(dpkg --print-architecture)" \
    && case "$ARCH" in \
        amd64) TT_ARCH="x86_64" ;; \
        arm64) TT_ARCH="arm64" ;; \
        *) echo "Unsupported architecture: $ARCH" >&2; exit 1 ;; \
    esac \
# pg_timetable: standalone Go database-driven job scheduler binary
    && curl -fsSL -o /tmp/pg_timetable.deb "https://github.com/cybertec-postgresql/pg_timetable/releases/download/v7.1.0/pg_timetable_Linux_${TT_ARCH}.deb" \
# pg_graphql: auto-generated GraphQL API over PostgreSQL schemas
    && curl -fsSL -o /tmp/pg_graphql.deb "https://github.com/supabase/pg_graphql/releases/download/v1.6.2/pg_graphql-v1.6.2-pg16-${ARCH}-linux-gnu.deb" \
# pg_search: ParadeDB BM25 full-text search & Tantivy indexing
    && curl -fsSL -o /tmp/pg_search.deb "https://github.com/paradedb/paradedb/releases/download/v0.26.6/postgresql-16-pg-search_0.26.6-1PARADEDB-bookworm_${ARCH}.deb" \
    && apt-get install -y --no-install-recommends \
        /tmp/pg_timetable.deb \
        /tmp/pg_graphql.deb \
        /tmp/pg_search.deb \
    && rm -rf \
        /tmp/pgvector /tmp/pg_stat_monitor /tmp/pg_squeeze /tmp/pg_ivm \
        /tmp/pg_background /tmp/pg_jobmon /tmp/pg_profile.tar.gz \
        /tmp/pgmq /tmp/pg_net /tmp/pgsodium \
        /tmp/pg_uuidv7 /tmp/pg_hashids /tmp/pgjwt /tmp/age \
        /tmp/sqlite_fdw /tmp/redis_fdw /tmp/temporal_tables /tmp/pg_auth_mon \
        /tmp/pg_timetable.deb /tmp/pg_graphql.deb /tmp/pg_search.deb \
        /var/lib/apt/lists/* \
    && apt-get purge -y --auto-remove \
        curl gnupg git build-essential postgresql-server-dev-16 \
        flex bison libcurl4-openssl-dev libsodium-dev libsqlite3-dev libhiredis-dev

RUN if grep -q "^#shared_preload_libraries = ''" /usr/share/postgresql/16/postgresql.conf.sample; then \
        sed -i "s/^#shared_preload_libraries = ''/shared_preload_libraries = 'pg_stat_statements'/" /usr/share/postgresql/16/postgresql.conf.sample; \
    else \
        echo "shared_preload_libraries = 'pg_stat_statements'" >> /usr/share/postgresql/16/postgresql.conf.sample; \
    fi

COPY init.sql /docker-entrypoint-initdb.d/
