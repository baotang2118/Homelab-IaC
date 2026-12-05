CREATE EXTENSION IF NOT EXISTS vector;

-- Enable built-in PostgreSQL 16 contrib extensions available in the image.
-- (plpgsql is enabled by default; server-only plugins such as auto_explain,
-- auth_delay, passwordcheck, basebackup_to_shell, basic_archive, and sepgsql
-- do not expose SQL extensions via CREATE EXTENSION.)
DO $$
DECLARE
    ext_name text;
    builtin_extensions text[] := ARRAY[
        'adminpack',
        'amcheck',
        'autoinc',
        'bloom',
        'btree_gin',
        'btree_gist',
        'citext',
        'cube',
        'dblink',
        'dict_int',
        'dict_xsyn',
        'earthdistance',
        'file_fdw',
        'fuzzystrmatch',
        'hstore',
        'insert_username',
        'intagg',
        'intarray',
        'isn',
        'lo',
        'ltree',
        'moddatetime',
        'old_snapshot',
        'pageinspect',
        'pg_buffercache',
        'pg_freespacemap',
        'pg_prewarm',
        'pg_stat_statements',
        'pg_surgery',
        'pg_trgm',
        'pg_visibility',
        'pg_walinspect',
        'pgcrypto',
        'pgrowlocks',
        'pgstattuple',
        'postgres_fdw',
        'refint',
        'seg',
        'sslinfo',
        'tablefunc',
        'tcn',
        'tsm_system_rows',
        'tsm_system_time',
        'unaccent',
        'uuid-ossp',
        'xml2'
    ];
BEGIN
    FOREACH ext_name IN ARRAY builtin_extensions
    LOOP
        IF EXISTS (SELECT 1 FROM pg_available_extensions WHERE name = ext_name) THEN
            EXECUTE format('CREATE EXTENSION IF NOT EXISTS %I CASCADE', ext_name);
        END IF;
    END LOOP;
END
$$;
