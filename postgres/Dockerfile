FROM postgres:18.7-trixie AS extensions

ARG PG_MAJOR=18
ARG PGVECTOR_VERSION=v1.0.0
ARG PGVECTORSCALE_VERSION=0.9.1
ARG PG_VECTORSEARCH_VERSION=v0.2.0

ENV CARGO_HOME=/usr/local/cargo \
    RUSTUP_HOME=/usr/local/rustup \
    PATH=/usr/local/cargo/bin:$PATH

RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        clang \
        curl \
        git \
        libclang-dev \
        meson \
        ninja-build \
        pkg-config \
        postgresql-server-dev-${PG_MAJOR} \
    && rm -rf /var/lib/apt/lists/*

RUN git clone --depth 1 --branch ${PGVECTOR_VERSION} https://github.com/pgvector/pgvector.git /tmp/pgvector \
    && make -C /tmp/pgvector PG_CONFIG=/usr/local/bin/pg_config \
    && make -C /tmp/pgvector install PG_CONFIG=/usr/local/bin/pg_config

RUN curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --profile minimal \
    && cargo install --locked cargo-pgrx --version 0.16.1

RUN git clone --depth 1 --branch ${PGVECTORSCALE_VERSION} https://github.com/timescale/pgvectorscale.git /tmp/pgvectorscale \
    && cd /tmp/pgvectorscale/pgvectorscale \
    && cargo pgrx init --pg18 /usr/local/bin/pg_config \
    && cargo pgrx install --release

RUN git clone --depth 1 --branch ${PG_VECTORSEARCH_VERSION} https://github.com/timescale/pg_vectorsearch.git /tmp/pg_vectorsearch \
    && cd /tmp/pg_vectorsearch \
    && meson setup builddir --buildtype=release -Dpostgresql=enabled -Dpg_config=/usr/local/bin/pg_config -Dtools=disabled \
    && meson compile -C builddir \
    && meson install -C builddir

FROM postgres:18.7-trixie

COPY --from=extensions /usr/local/lib/postgresql/ /usr/local/lib/postgresql/
COPY --from=extensions /usr/local/share/postgresql/extension/ /usr/local/share/postgresql/extension/
COPY initdb/10-vector-extensions.sql /docker-entrypoint-initdb.d/10-vector-extensions.sql

RUN if grep -q "^#shared_preload_libraries = ''" /usr/share/postgresql/18/postgresql.conf.sample; then \
        sed -i "s/^#shared_preload_libraries = ''/shared_preload_libraries = 'pg_stat_statements'/" /usr/share/postgresql/18/postgresql.conf.sample; \
    else \
        echo "shared_preload_libraries = 'pg_stat_statements'" >> /usr/share/postgresql/18/postgresql.conf.sample; \
    fi
