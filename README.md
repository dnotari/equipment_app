# CSUN Equipment Checkout - Minimal Rust Web App

A deliberately small web app for interacting with the Phase 3 MySQL database. It uses:

- Rust and Axum for the web server;
- SQLx for MySQL queries;
- plain HTML, CSS, and JavaScript for the browser interface.

The easiest way to run everything is Docker. The app and a MySQL 8.0 database start
together, and the schema in `db/init/` is loaded automatically on first launch.

## Quick start (all platforms)

### Prerequisites

| Platform | What to install |
| --- | --- |
| Windows 10/11 | [Docker Desktop](https://docs.docker.com/desktop/setup/install/windows-install/) with the WSL 2 backend. Start Docker Desktop before running commands. |
| macOS | [Docker Desktop](https://docs.docker.com/desktop/setup/install/mac-install/) for Apple Silicon or Intel. Start Docker Desktop before running commands. |
| Linux | [Docker Engine](https://docs.docker.com/engine/install/) plus the Compose plugin. |

Verify Docker is installed and running:

```bash
docker --version
docker compose version
```

On Linux, if you get a permission error, add yourself to the `docker` group and log
out/in (or restart your session):

```bash
sudo usermod -aG docker "$USER"
```

If `docker compose` is not found on Linux, install the Compose plugin for your
distribution from the Docker documentation.

### Get the project

If you have the folder already, open a terminal in it. Otherwise clone it:

```bash
git clone <repository-url> equipment_app
cd equipment_app
```

Windows PowerShell example:

```powershell
cd path\to\equipment_app
```

### Start the stack

From the project folder, run:

```bash
docker compose up --build
```

The first run builds the Rust app and imports the database schema, so it can take a
few minutes. Wait for output similar to:

```text
equipment_app-db-1   ... healthy
equipment_app-app-1  ... started
```

Then open <http://127.0.0.1:3000> in a browser.

### Stop the stack

Press `Ctrl+C` to stop the foreground process, or from another terminal run:

```bash
docker compose down
```

The database is stored in a Docker volume. To also delete the database and start
completely fresh next time:

```bash
docker compose down -v
```

## Docker configuration

The defaults are intended for local development only:

- App: <http://127.0.0.1:3000>
- MySQL: `127.0.0.1:3306`
- Database: `csun_equipment_checkout`
- Root password: `change-me`

To override the database name or root password, create a `.env` file in the project
folder (never commit it):

```bash
MYSQL_ROOT_PASSWORD=your-local-password
MYSQL_DATABASE=csun_equipment_checkout
```

Docker Compose builds the app's `DATABASE_URL` automatically and points it at the
`db` service. You do not need to set `DATABASE_URL` for the Docker workflow.

Useful commands:

```bash
docker compose ps                 # show container status
docker compose logs -f app        # follow app logs
docker compose build --no-cache   # rebuild the app image from scratch
```

## Run without Docker (optional, for development)

You only need this if you want to run the Rust app directly on your machine.

1. Install Rust with [rustup](https://rustup.rs/).
2. Install MySQL 8.0 and create the database from `db/init/001-schema.sql`:

   ```bash
   mysql -u root -p < db/init/001-schema.sql
   ```

3. Copy the example environment file and edit `DATABASE_URL` for your MySQL server:

   ```bash
   cp .env.example .env
   ```

   Windows PowerShell:

   ```powershell
   Copy-Item .env.example .env
   ```

4. Run the app:

   ```bash
   cargo run
   ```

5. Open <http://127.0.0.1:3000>.

## Troubleshooting

**Port 3000 or 3306 is already in use.** Stop the other process, or change the host
port mappings in `docker-compose.yml` (for example `"3001:3000"` and `"3307:3306"`).

**`docker compose` is not recognized.** Install the Compose plugin for your Docker
installation. On Linux it is usually packaged as `docker-compose-plugin`.

**The app container exits because it cannot reach MySQL.** Make sure the `db`
container is healthy with `docker compose ps`, then check `docker compose logs db`.
MySQL can take 20-30 seconds to initialize on the first run.

**Database changes do not appear.** Init scripts only run when the database volume
is empty. Use `docker compose down -v` before starting again.

## Included functions

- View equipment and availability;
- View active and overdue checkouts;
- View reservations;
- Create a checkout for an available item;
- Return an active checkout and record the return condition.

The app intentionally keeps the UI and backend small. Authentication, role permissions,
reservation approval, and production deployment should be added later rather than hidden
inside this first prototype.

## Project layout

```text
.
├── src/main.rs              Rust/Axum web server
├── static/index.html        Browser interface
├── db/init/001-schema.sql   Database schema and sample data
├── Dockerfile               Multi-stage image build
├── docker-compose.yml       App + MySQL stack
└── .env.example             Environment template for native runs
```
