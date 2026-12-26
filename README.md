# UniCloud

<div align="center">

**Multi-cloud file management: a work in progress**

[![CI](https://github.com/paulkokos/UniCloud/workflows/UniCloud%20CI%20Pipeline/badge.svg)](https://github.com/paulkokos/UniCloud/actions)
[![Release](https://img.shields.io/github/v/release/paulkokos/UniCloud)](https://github.com/paulkokos/UniCloud/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Java](https://img.shields.io/badge/Java-17-orange.svg)](https://openjdk.org/)
[![Spring Boot](https://img.shields.io/badge/Spring%20Boot-3.5-brightgreen.svg)](https://spring.io/projects/spring-boot)
[![PostgreSQL](https://img.shields.io/badge/PostgreSQL-15-316192.svg)](https://www.postgresql.org/)

</div>

## Overview

UniCloud aims to manage files across several cloud storage providers (Google Drive, OneDrive,
iCloud) from one place. Today it is a Spring Boot backend with user management, a PostgreSQL
schema, a hardened container image and a CI pipeline. The cloud features, login and the desktop
client are **not implemented yet**; see [Planned](#planned).

> **The REST API is closed.** Only `GET /api/actuator/health` is public, and it returns only
> `{"status":"UP"}`. Every other request is refused (HTTP 403) until authentication is wired in:
> no login, token or other authentication mechanism is configured yet.

## Implemented

- **User management REST API** (`/api/users`): list, get, search, create, update, delete,
  change status, statistics, username and email availability. Spring Boot 3.5, Spring Data JPA,
  PostgreSQL. Closed until authentication exists (see above).
- **Deny-by-default security**: only the health check is public, and it shows only the status.
  CSRF protection is on; the token is kept in a cookie, so the API keeps no session.
- **Database migrations with Flyway**: the schema (`unicloud` and `audit`) is created on first
  start; Hibernate validates it against the entities at every start.
- **Fail-fast configuration**: the application refuses to start without `DB_URL`,
  `DB_USERNAME` and `DB_PASSWORD`. The jar contains no credentials.
- **Production container image** ([Dockerfile](Dockerfile)): multi-stage build, JRE-only Alpine
  runtime, non-root user (uid 1001), the jar is read-only for that user, health check without
  extra packages, and `java` runs as PID 1, so `docker stop` shuts it down gracefully.
- **Docker Compose** stacks for development and production.
- **Tests**: unit tests (JUnit 5, Mockito, H2, MockMvc with the real security rules) and
  integration tests against a real PostgreSQL with [Testcontainers](https://testcontainers.com/).
- **CI** on GitHub Actions: build, unit tests, integration tests, coverage, and a Docker
  Compose run that waits for the backend to become healthy.

## Planned

Not implemented yet:

- **Login and authentication** (JWT). Code for JWT and an auth controller exists in the package
  `com.unicloudapp`, but the application does not load it (see
  [Known limitations](#known-limitations)).
- **Cloud provider integration** (Google Drive, OneDrive, iCloud). Only the provider names and the
  database tables exist.
- **File synchronisation** between providers.
- **Storage analytics**. Only an unused SQL function (`get_user_storage_stats`) exists.
- **Email verification and password reset by email.** No email is sent.
- **Desktop client.** The JavaFX module opens a window whose buttons only print to the console.
- **Spring Boot 4.1** upgrade.
- **Supply chain security**: image scanning, SBOM, signed images published to a registry.
- **TLS** in front of the backend.

## Known limitations

- **No authentication**, so the API cannot be used outside the tests.
- `POST /api/users/{id}/verify-email` marks the email as verified and activates the account
  without checking a token.
- **Two package roots**: the running application loads `com.unicloud.*`; the classes in
  `com.unicloudapp.*` (JWT, auth controller, other entities) are compiled but never loaded.
- **Spring Boot 3.5** is out of open-source support since June 2026.
- The backend connects with the database user that owns the schema and runs the migrations.
  In the Compose stacks this is the container's PostgreSQL superuser. There is no separate
  least-privilege runtime user.
- The production stack serves plain HTTP on port 8080; there is no TLS.
- **Databases created by the old `sql/init.sql` are not upgraded.** They have tables but no
  Flyway history, so the application refuses to start on them and changes nothing. There is no
  conversion of the old ENUM columns; start with an empty database. The Compose volume has a
  new name, so the stacks do not reuse an old `unicloud-postgres-data` volume.
- Base images are referenced by tag, not by digest.
- Checkstyle, SpotBugs and the OWASP dependency check do not block the CI pipeline.
- Parts of [docs/](docs/) describe an older state of the project.

## Quick start

### Prerequisites

- Java 17 or newer
- Maven 3.8 or newer
- Docker with Compose v2 (`docker compose`); integration tests and the stacks need it

### Build and test

```bash
git clone https://github.com/paulkokos/UniCloud.git
cd UniCloud

mvn clean verify                                  # unit + integration tests
scripts/testing/run-tests.sh --skip-integration   # unit tests only, no Docker needed
```

### Development stack (Docker)

```bash
docker compose -f docker-compose.yml -f docker-compose.dev.yml up -d --build
curl http://localhost:8080/api/actuator/health    # {"status":"UP"}
```

| Service | Address | Notes |
|---------|---------|-------|
| Backend | http://localhost:8080/api | every endpoint except the health check returns 403 |
| Health check | http://localhost:8080/api/actuator/health | public, status only |
| PostgreSQL | 127.0.0.1:5433 | `dev_user` / `dev_password`, local throwaway database |
| Adminer (database UI) | http://127.0.0.1:8081 | same credentials |
| Java debugger | 127.0.0.1:5005 | |

Stop it with `docker compose -f docker-compose.yml -f docker-compose.dev.yml down`
(add `-v` to delete the development database as well).

### Backend on the host

```bash
scripts/startup/start-backend.sh
```

This starts the development PostgreSQL in Docker and the backend with Maven and the `dev`
profile.

| Script | What it does |
|--------|--------------|
| `scripts/startup/start-backend.sh` | Dev PostgreSQL in Docker + backend with Maven |
| `scripts/startup/start-backend-local.sh` | Backend against a PostgreSQL on the host (port 5432) |
| `scripts/startup/start-fullstack.sh` | Backend + desktop window |
| `scripts/startup/start-fullstack-docker.sh` | Dev stack in Docker + desktop window |
| `scripts/startup/start-desktop.sh` | Desktop window only |
| `scripts/startup/stop-backend.sh` | Stops the backend and, optionally, the Docker services |
| `scripts/debug/start-backend-debug.sh` | Backend with the debugger on 127.0.0.1:5005 |
| `scripts/debug/start-backend-debug-suspend.sh` | Same, waits for the debugger before starting |
| `scripts/testing/run-tests.sh` | Unit and integration tests (`--skip-integration`, `--module`, `--coverage`) |
| `scripts/utils/set-version.sh` | Changes the project version |

All scripts change to the repository root first, so they work from any directory. See
[scripts/README.md](scripts/README.md) and [docs/debugging/](docs/debugging/).

### Production stack (Docker)

```bash
cp .env.template .env      # set DB_USERNAME and DB_PASSWORD; never commit .env
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d --build --wait
```

Compose refuses to start this stack without `DB_USERNAME` and `DB_PASSWORD`. PostgreSQL gets
no published port, and the backend restarts automatically and has resource limits.

## Configuration

| Variable | Required | Meaning |
|----------|----------|---------|
| `DB_URL` | yes | JDBC URL, for example `jdbc:postgresql://postgres:5432/unicloud` |
| `DB_USERNAME` | yes | Database user |
| `DB_PASSWORD` | yes | Database password |
| `SPRING_PROFILES_ACTIVE` | no | `dev` for more logging and SQL output; the default settings are the production settings |
| `JAVA_OPTS` | no | JVM options for the container |

There are no default credentials: without the three database variables the application stops
at startup with a message that names the missing variable.

## Container image

```bash
docker build -t unicloud-backend .
```

- **Build stage**: `maven:3.9-eclipse-temurin-17` builds the backend and the common module.
- **Runtime stage**: `eclipse-temurin:17-jre-alpine` with the jar only; no build tools, no curl.
- Runs as `unicloudapp` (uid 1001); the jar belongs to root and cannot be modified.
- `HEALTHCHECK` calls `/api/actuator/health` with BusyBox `wget` from the base image.
- `ENTRYPOINT` uses `exec`, so `java` is PID 1, receives `SIGTERM` from `docker stop`, and
  Spring Boot shuts down gracefully.
- Logs go to stdout (`docker logs`); the application writes no files of its own.

## Testing

| Kind | Where | Runs with |
|------|-------|-----------|
| Unit tests (H2, Mockito, MockMvc) | `*Test.java` | `mvn test` |
| Integration tests (PostgreSQL in Testcontainers) | `*IT.java`, tagged `integration` | `mvn verify` |

The integration test starts the real application against an empty PostgreSQL: Flyway migration,
schema validation, the health check, user create/read/list/delete as an authenticated test user,
and anonymous requests refused.

Coverage report: `mvn clean verify`, then open `unicloud-backend/target/site/jacoco/index.html`.

## Continuous integration

[.github/workflows/ci.yml](.github/workflows/ci.yml) runs on pushes to `master`, `develop` and
`feature/**`, and on pull requests to `master` and `develop`:

1. Build all modules
2. Unit tests
3. Integration tests (Testcontainers)
4. Code coverage (JaCoCo)
5. Code quality and security scans (Checkstyle, SpotBugs, OWASP; not blocking yet)
6. Docker: build the dev stack, start it and wait until the backend is healthy, with a time limit
7. Summary

## Database

Flyway migrations live in
[unicloud-backend/src/main/resources/db/migration](unicloud-backend/src/main/resources/db/migration).
Schema `unicloud`: `users`, `cloud_accounts`, `files`, `user_sessions`, `app_settings`; schema
`audit`: `file_operations`. No users are seeded.

## API

All endpoints are below `/api` and need authentication, which is not available yet (see
[Overview](#overview)).

```
GET    /api/actuator/health            public, returns {"status":"UP"}

GET    /api/users                      list users
GET    /api/users/{id}                 get user by id
GET    /api/users/username/{username}  get user by username
GET    /api/users/email/{email}        get user by email
GET    /api/users/status/{status}      list users by status
GET    /api/users/search?query=...     search by username or email
POST   /api/users                      create user
PUT    /api/users/{id}                 update user
DELETE /api/users/{id}                 delete user
POST   /api/users/{id}/verify-email    mark email as verified (see Known limitations)
PUT    /api/users/{id}/status          change status
GET    /api/users/stats                user statistics
GET    /api/users/check-username/{u}   is the username available
GET    /api/users/check-email/{e}      is the email available
```

## Project structure

```
UniCloud/
├── unicloud-backend/        Spring Boot REST API
│   └── src/main/
│       ├── java/com/unicloud/backend/   application, config, controller, service, repository
│       └── resources/
│           ├── application.yml          the only configuration file
│           └── db/migration/            Flyway migrations
├── unicloud-common/         JPA entities and DTOs (com.unicloud.common)
├── unicloud-desktop/        JavaFX window (placeholder)
├── scripts/                 startup, debug, testing and version scripts
├── Dockerfile               production image
├── Dockerfile.dev           development image (debugger enabled)
├── docker-compose.yml       base services (no credentials)
├── docker-compose.dev.yml   development overlay
└── docker-compose.prod.yml  production overlay
```

## Versioning

[Semantic Versioning](https://semver.org/). The current version is `0.1.0-SNAPSHOT`: the API may
change, and the project is not ready for production use.

```bash
scripts/utils/set-version.sh patch     # 0.1.0 -> 0.1.1
scripts/utils/set-version.sh minor     # 0.1.5 -> 0.2.0
scripts/utils/set-version.sh release   # remove -SNAPSHOT
```

See [CHANGELOG.md](CHANGELOG.md) for the history.

## Contributing

See [.github/CONTRIBUTING.md](.github/CONTRIBUTING.md) and
[docs/setup/COMMIT_GUIDELINES.md](docs/setup/COMMIT_GUIDELINES.md). Run `mvn clean verify`
before opening a pull request.

## License

MIT, see [LICENSE](LICENSE).

## Author

- **Paul Kokos** - [@paulkokos](https://github.com/paulkokos)
