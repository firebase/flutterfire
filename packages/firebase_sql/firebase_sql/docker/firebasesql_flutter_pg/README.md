# Postgrest Server Container for Integration Testing

This directory contains a Docker Compose setup for a Postgrest server.

Here is a summary of the detailed steps from below:

1. Install `podman`, such as via homebrew: `brew install podman`
2. On macOS, initialize Podman's Linux VM: `podman machine init`
3. On macOS, start Podman's Linux VM: `podman machine start`
4. Start the containers: `podman compose up -d`
5. Stop the containers: `podman compose down`
6. Stop and wipe the containers: `podman compose down -v`

Once the container is running, the following endpoints are exposed:

* Postgresql Server: `127.0.0.1:12800` with database name `dbwnnavag3jg`
* pgadmin4 Web UI: [http://127.0.0.1:12801](http://127.0.0.1:12801) (`admin@example.com` with password `hyh5tttjj5`)
* Postgrest Server: `127.0.0.1:12802`
* Swagger Web UI: [http://127.0.0.1:12803](http://127.0.0.1:12803)
