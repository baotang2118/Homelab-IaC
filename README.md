# Homelab-IaC

Docker Compose configuration for a local homelab stack.

The root [compose.yaml](compose.yaml) is the entry point and composes the
configuration in the component directories.

## Layout

- `airflow/` - Airflow image and Compose configuration
- `n8n/` - N8n Compose configuration
- `nginx/` - Reverse proxy configuration
- `postgres/` - PostgreSQL image, Compose configuration, and initialization
- `qdrant/` - Qdrant Compose configuration
- `redis/` - Redis Compose configuration
- `seaweedfs/` - SeaweedFS Compose configuration

## Prerequisites

- Docker Engine and Docker Compose with `include` support
- Host resources sufficient for the enabled services

Compose and [.env.example](.env.example) are the source of truth for service
configuration and environment variables. Configuration details are not
duplicated here.

## Setup

1. Create `.env` from [.env.example](.env.example) and fill the placeholders.
2. Prepare the external/runtime-only prerequisites required by the component
   Compose files, including the pgAdmin external volume and SeaweedFS S3
   identities file.
3. Provision the application roles/databases described by your environment
   after PostgreSQL is healthy.

Run Compose commands from the repository root.

## Start

```bash
docker compose up -d --build
docker compose ps
```

Stop the stack without deleting volumes:

```bash
docker compose down
```

## Maintenance

Use `docker compose logs`, `docker compose config`, and
`docker compose restart <service>` for routine inspection and recovery.

- Keep stable secrets/keys unchanged after initialization.
- Back up application databases and volumes before upgrading or rebuilding.
- Do not use destructive volume-pruning commands when data should be retained.
- Initialization behavior and persistent-volume layout are defined in the
  component configurations.

Local `.env` files and generated/secret runtime files should not be committed.
