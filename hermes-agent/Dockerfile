FROM postgres:16-bookworm

RUN apt-get update \
    && apt-get install -y --no-install-recommends git build-essential postgresql-server-dev-16 ca-certificates \
    && git clone --branch v0.8.1 --depth 1 https://github.com/pgvector/pgvector.git /tmp/pgvector \
    && make -C /tmp/pgvector OPTFLAGS="" \
    && make -C /tmp/pgvector OPTFLAGS="" install \
    && rm -rf /tmp/pgvector /var/lib/apt/lists/* \
    && apt-get purge -y --auto-remove git build-essential postgresql-server-dev-16

COPY init.sql /docker-entrypoint-initdb.d/
