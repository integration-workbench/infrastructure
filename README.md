# Integration Workbench Infrastructure

Run Integration Workbench locally with Docker Compose or [Docker Desktop Kubernetes](#run-with-local-kubernetes). The stack builds Angular, Record Service, and CRM Integration Service from sibling checkouts and runs MySQL 8.4 and a single-broker Apache Kafka 4.1, each with a persistent volume.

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
| Kafka | `kafka:19092` inside Compose, `localhost:9092` from the host |

Angular runs its development server and proxies `/contacts` to Record Service. The host ports bind to loopback, so the browser, Postman, and Kafka clients on your computer can reach them from the host.

## Use Kafka

Kafka runs as a single local broker with no encryption or authentication. It is for local development only. It has two listeners because a Kafka client connects to whatever address the broker returns. Containers in Compose use `kafka:19092`, and programs running directly on your computer use `localhost:9092`. Use the address that matches where the client runs.

No application sends or reads Kafka messages yet.

Automatic topic creation is off, so create each topic before an application uses it. Writing to a missing topic fails with `Topic ... not present in metadata`. Kafka creates its own internal topics, such as `__consumer_offsets`, which stores consumer group positions.

Start Kafka on its own and wait for its health check.

```sh
docker compose up -d --wait kafka
```

The image includes Kafka's command-line tools. Create, list, write to and read from a topic.

```sh
docker compose exec kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --create --topic smoke-test
docker compose exec kafka /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:9092 --list
docker compose exec kafka /opt/kafka/bin/kafka-console-producer.sh --bootstrap-server localhost:9092 --topic smoke-test
docker compose exec kafka /opt/kafka/bin/kafka-console-consumer.sh --bootstrap-server localhost:9092 --topic smoke-test --from-beginning
```

The producer sends each line you type as a message. Stop the producer and consumer with Ctrl+C. Add `--group <name>` to the consumer to save its position, then check its lag.

```sh
docker compose exec kafka /opt/kafka/bin/kafka-consumer-groups.sh --bootstrap-server localhost:9092 --describe --group <name>
```

Run these commands from PowerShell. Git Bash rewrites the `/opt/kafka/...` paths unless you set `MSYS_NO_PATHCONV=1`.

Desktop Kafka clients, such as the Confluent plugin for JetBrains IDEs, connect to `localhost:9092` with no authentication.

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

`docker compose down` keeps the `mysql-data` and `kafka-data` volumes, so topics and messages survive a restart. Avoid `docker compose down -v`, which deletes both volumes. This Compose project has its own database volume, so a fresh stack can show an empty contact list even if your standalone Record Service database already has records.

## Run with local Kubernetes

Use Windows PowerShell and Docker Desktop in Linux container mode. The launcher builds the three application images in Docker Desktop's `desktop-linux` context and deploys the stack to the `default` namespace of the local `docker-desktop` Kubernetes cluster.

### Create the cluster

1. Open the Kubernetes view in Docker Desktop and choose **Create cluster**. On versions with the Kubernetes options under **Settings → Kubernetes**, select **Enable Kubernetes**.
2. Choose **kubeadm** as the provisioner, create the cluster or apply the settings, and wait for the single node to start. [Docker Desktop Kubernetes setup](https://docs.docker.com/desktop/use-desktop/kubernetes/)
3. Check that `docker-desktop` reports `Ready`.

```powershell
kubectl --context docker-desktop get nodes
```

### Prepare the local files

Follow [Clone the repositories](#clone-the-repositories) and [Configure the services](#configure-the-services) above. The Kubernetes launcher uses the same `record.env` and `crm.env` files.

Create `mysql.env` next to `compose.yaml`. Match `MYSQL_USER` and `MYSQL_PASSWORD` to `DB_USERNAME` and `DB_PASSWORD` in `record.env`, and replace the example root password with your own local value.

```dotenv
MYSQL_DATABASE=record_service
MYSQL_USER=record_app
MYSQL_PASSWORD=local-record-password
MYSQL_ROOT_PASSWORD=replace-with-a-local-root-password
```

Place your Salesforce signing key and certificate at `%USERPROFILE%\.secrets\crm-integration-service\server.key` and `%USERPROFILE%\.secrets\crm-integration-service\server.crt`. The launcher requires both files and mounts them into the CRM container through a Kubernetes Secret. Keep the signing files outside Git. The three env files are Git-ignored. [CRM configuration](https://github.com/integration-workbench/crm-integration-service#local-configuration)

### Build and start

From the `infrastructure` directory, run the launcher.

```powershell
.\up-k8s.ps1
```

The script builds the application images, creates or updates the Kubernetes Secrets, and starts MySQL and then Kafka before the apps. It prints the Angular URL once a contact-list request succeeds through the Angular proxy. Open [http://localhost:14200](http://localhost:14200) and [try an import](#try-an-import) using the Angular buttons.

Use this command to check the workloads and the storage claims.

```powershell
kubectl --context docker-desktop -n default get deployments,pods,services,pvc
```

### Use Kafka in Kubernetes

The Kubernetes broker uses the same settings as Compose. Pods in the cluster connect to `kafka:19092` through the `kafka` Service. The Service does not publish Kafka outside the cluster.

To connect from your computer, forward port `29092` to the Kafka pod and keep this command running.

```powershell
kubectl --context docker-desktop -n default port-forward deployment/kafka 29092:29092
```

Clients on your computer then connect to `localhost:29092`. The port differs from Compose's `9092`, so both brokers can run at the same time. Forward the deployment, not `service/kafka`, because the Service only exposes `19092`. The forward stops when the Kafka pod restarts. Run the command again to reconnect.

Use the command-line tools inside the pod in the same way as with Compose.

```powershell
kubectl --context docker-desktop -n default exec deployment/kafka -- /opt/kafka/bin/kafka-topics.sh --bootstrap-server localhost:29092 --list
```

### Stop the workloads and keep the data

From the `infrastructure` directory, run the stop script.

```powershell
.\down-k8s.ps1
```

The script deletes the deployments and Services and keeps the storage claims. These commands do the same.

```powershell
kubectl --context docker-desktop -n default delete deployment angular-app record-service crm-integration-service kafka mysql --ignore-not-found
kubectl --context docker-desktop -n default delete service angular-app record-service crm-integration-service kafka mysql --ignore-not-found
```

Kubernetes stores MySQL data in the `mysql-data` PersistentVolumeClaim and Kafka data in the `kafka-data` claim, separate from Compose's volumes. Stopping the workloads preserves both claims, so rerunning `up-k8s.ps1` reuses the same database. The MySQL image uses the env file's passwords at first initialization. Changing `mysql.env` later does not change existing database passwords. Deleting the claim or resetting the cluster can remove the Kubernetes database.

[Integration Workbench overview](https://github.com/integration-workbench)
