# Infrastructure

Runs the whole Integration Workbench stack locally: MySQL 8.4, [record-service](../record-service), [crm-integration-service](../crm-integration-service) and [angular-app](../angular-app). The services are built from sibling checkouts, so all four repos must sit side by side.

## Layout

- `compose.yaml`: Docker Compose stack.
- `k8s/`: Kubernetes manifests for Docker Desktop (`angular-app`, `crm-integration-service`, `mysql`, `record-service`).
- `up-k8s.ps1` and `down-k8s.ps1`: PowerShell helpers to start and stop the local Kubernetes setup.
- `record.env`, `crm.env` and `mysql.env`: local settings, ignored by git.

## Commands

```sh
docker compose up -d mysql          # wait for "ready for connections"
docker compose up -d --build
docker compose ps
```

## Conventions

- This is a local development setup, not a production deployment.
- Start MySQL first on a fresh setup. Record Service runs Flyway migrations at startup.
- Real credentials go only in the git-ignored env files and are never committed.

## Working agreements

- Explain your reasoning and discuss design choices before changing code. Make small changes that are easy to review, and ask before editing files.
- Review honestly: point out bugs, missing tests and risky assumptions.
- Never read, print, edit or commit secrets (`*.env` files, `.secrets/`, signing keys). Keep credentials out of the repository.
- Keep the README accurate when behavior changes, and describe only what is built and tested.
- Branches are named `KAN-<number>-short-description`; commit messages usually start `KAN-<number> - `. Changes reach `master` through pull requests.
