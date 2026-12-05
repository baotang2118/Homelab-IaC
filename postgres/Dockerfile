FROM postgres:18-bookworm

RUN if grep -q "^#shared_preload_libraries = ''" /usr/share/postgresql/18/postgresql.conf.sample; then \
        sed -i "s/^#shared_preload_libraries = ''/shared_preload_libraries = 'pg_stat_statements'/" /usr/share/postgresql/18/postgresql.conf.sample; \
    else \
        echo "shared_preload_libraries = 'pg_stat_statements'" >> /usr/share/postgresql/18/postgresql.conf.sample; \
    fi
