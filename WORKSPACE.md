# Integration Workbench: how the repos fit together

The shared picture across all four repos. Each repo's own `CLAUDE.md` covers that service's details. Load this file from a `CLAUDE.md` in the folder that holds the repos, with the line `@infrastructure/WORKSPACE.md`.

## Repos

| Repo | What it is |
| --- | --- |
| `record-service` | Spring Boot API (port 8081) that owns the contacts, stored in MySQL. |
| `crm-integration-service` | Spring Boot service (port 8080) that reads contacts from Salesforce and HubSpot. Read-only today. |
| `angular-app` | Angular front end: the Contacts screen and the import buttons. |
| `infrastructure` | Runs everything locally: Docker Compose (`compose.yaml`) or Docker Desktop Kubernetes (`k8s/`). |

Each is a separate Git repo, and they must sit side by side, because `infrastructure` builds the others from sibling folders.

## How they talk today

- `angular-app` calls `record-service` over REST (`/contacts`, `/contacts/imports`).
- `record-service` imports contacts by calling `crm-integration-service` over HTTP (a Spring Batch job).
- `record-service` stores everything in MySQL 8.4. Flyway migrations run at startup.
- Kafka 4.1 runs locally with automatic topic creation turned off. Apps on the host connect to `localhost:9092`; containers in Compose use `kafka:19092`.

## Sync design

Decided, and built only where marked.

- **Record Service is the system of record.** It holds the master copy of every contact.
- **Local changes become events (built):** creating or editing a contact through the API saves an event in `outbox_events`, in the same transaction. Imports and saves that change nothing create no event.
- **Events carry the whole contact,** with its version and its known CRM links. A reader that missed an event still ends up correct, and ignores events older than the version it already has. Each event has a unique `eventId`, so duplicates can be recognised later (KAN-37).
- **Sending (planned, KAN-31):** Record Service sends outbox events to Kafka, keyed by contact ID so each contact's events stay in order, and creates the topic itself at startup.
- **Reading (planned, KAN-31):** CRM Integration Service reads the events with one consumer group per CRM, so each CRM keeps its own place in the topic.
- **Changes from the CRMs (planned, KAN-110):** inbound changes are tagged with where they came from, so they are not sent back to their source (KAN-116). Edits to different fields are combined. When both sides change the same field differently, the local value stays and the clash goes to a person to resolve (KAN-27). A reconciliation run finds contacts that drifted out of sync (KAN-122).
- **Guest or session contacts (planned, KAN-53)** must never sync to real CRM accounts.

## Working across repos

- The folder holding the repos is not a Git repo. Run Git inside the repo being changed, and check its branch first.
- A feature that spans services gets one branch per repo, with the same `KAN-<number>` key.
- Current status lives in Jira (project KAN) and in the branches, not in this file. Keep this file to decisions that change slowly.
