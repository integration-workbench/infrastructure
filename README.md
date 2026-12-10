# Integration Workbench Infrastructure

Run Integration Workbench locally with Docker Compose. The stack builds Angular, Record Service, and CRM Integration Service from sibling checkouts and runs MySQL 8.4 with a persistent volume.

## Prerequisites

- Docker with the Compose plugin, such as Docker Desktop.
- Git and network access for the initial image and dependency downloads.
- HubSpot OAuth settings for CRM Integration Service startup. Salesforce imports also require Salesforce JWT settings and signing files. [CRM configuration](https://github.com/integration-workbench/crm-integration-service#local-configuration)

## Clone the repositories

From your project directory, clone the four repositories side by side.

```sh
git clone https://github.com/integration-workbench/infrastructure.git
git clone https://github.com/integration-workbench/record-service.git
git clone https://github.com/integration-workbench/crm-integration-service.git
git clone https://github.com/integration-workbench/angular-app.git
cd infrastructure
```

## Configure the services

Create `record.env` beside `compose.yaml` using the checked-in local MySQL settings.

```dotenv
DB_URL=jdbc:mysql://mysql:3306/record_service
DB_USERNAME=record_app
DB_PASSWORD=local-record-password
CRM_BASE_URL=http://crm-integration-service:8080
```

Create `crm.env` in the same directory and fill in the values for your CRM accounts.

```dotenv
HS_CLIENT_ID=
HS_CLIENT_SECRET=
HS_REFRESH_TOKEN=
SF_CONSUMER_KEY=
SF_USER=
SF_LOGIN_URL=
```

Use real HubSpot values to start CRM Integration Service. Supply the `SF_*` settings and mount the signing files for Salesforce imports. Git ignores both env files. [CRM configuration](https://github.com/integration-workbench/crm-integration-service#local-configuration)

## Start the stack

On a fresh setup, start MySQL first and wait for its log to report `ready for connections` on port `3306`. Record Service runs Flyway migrations during startup.

```sh
docker compose up -d mysql
docker compose logs --tail 30 mysql
```

Build and start the full stack once MySQL is ready.

```sh
docker compose up -d --build
docker compose ps
```

| Service | Address |
| --- | --- |
| Angular app | [http://localhost:4200](http://localhost:4200) |
| Record Service | [http://localhost:8081/contacts](http://localhost:8081/contacts) |
| CRM Integration Service | `http://crm-integration-service:8080` inside Compose |
| MySQL | `mysql:3306` inside Compose |

Angular runs its development server and proxies `/contacts` to Record Service. The two host ports bind to loopback, so the browser and Postman can reach them from the host.

## Try an import

Update the local `crm_connections` entries to match the CRM accounts configured in `crm.env`. Then use **Import HubSpot** in Angular or send `POST /contacts/imports?source=HUBSPOT` to Record Service. Refresh or query `/contacts` to confirm the imported records are present. [Import prerequisites](https://github.com/integration-workbench/record-service#import-contacts)

For Salesforce, set `SALESFORCE_SIGNING_DIR` in your shell to the absolute path of the directory containing `server.key` and `server.crt`. Save the following override as `compose.salesforce.yaml` beside `compose.yaml`. It mounts the signing directory read-only.

```yaml
services:
  crm-integration-service:
    environment:
      JAVA_TOOL_OPTIONS: "-Duser.home=/app"
    volumes:
      - type: bind
        source: ${SALESFORCE_SIGNING_DIR:?Set SALESFORCE_SIGNING_DIR}
        target: /app/.secrets/crm-integration-service
        read_only: true
        bind:
          create_host_path: false
```

Recreate CRM Integration Service with the override, then use **Import Salesforce**. Keep the signing files outside the repositories.

```sh
docker compose -f compose.yaml -f compose.salesforce.yaml up -d crm-integration-service
```

## Logs and shutdown

```sh
docker compose logs -f record-service crm-integration-service
docker compose down
```

`docker compose down` keeps the `mysql-data` volume. This Compose project has its own database volume, so a fresh stack can show an empty contact list even if your standalone Record Service database already has records.

[Integration Workbench overview](https://github.com/integration-workbench)
