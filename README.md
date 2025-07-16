# TA training course - W1 example answer

## User Guides
Use the `./docker.sh` script to manage your Docker image and container lifecycle:

```bash
$ ./docker.sh
Need to specify the action:
    Usage: ./docker.sh {run|stop|build|rebuild|clean_container|clean_image} [options]
        run             - Run the Docker container
        stop            - Stop the Docker container if running
        build           - Build the Docker image
        rebuild         - Rebuild the Docker image without cache
        clean_container - Stop and remove the Docker container
        clean_image     - Remove the Docker image

    Options:
        --username | -u    USERNAME                  Set the username for the container (default: current user)
        --image-name | -i  IMAGE_NAME                Set the name of the Docker image (required for run/build)
        --cont-name | -c   CONTAINER_NAME            Set the name of the Docker container (required for run)
        --mount | -m       HOST_PATH:CONTAINER_PATH  Mount a host directory into the container (can be used multiple times)
```

### Command Explained
- `./docker.sh run`
    - Initial run (container does not exist; requires `--image-name` and `--cont-name`):
        - Builds the image (if missing) using provided `--image-name`
        - Starts a detached container with `-d -it`, setting up mounts, USERID/GROUPID, hostname, and port mapping
        - Opens an interactive shell in the container via `docker exec -it`
    - Subsequent runs (container already exists):
        - Starts the existing container if stopped, or attaches directly if already running
- `./docker.sh stop`
    - Stops the container named by `--cont-name`. If already stopped or not existing, silently exits.
- `./docker.sh build`
    - Builds the Docker image using `--image-name`
    - Injects build arguments for host user (USERNAME, UID, GID) to align permissions
- `./docker.sh rebuild`
    - Stops and removes any existing container and image
    - Rebuilds the image with `--no-cache`, applying host UID/GID as build arguments
- `./docker.sh clean_container`
    - Stops and removes the container if present
- `./docker.sh clean_image`
    - Deletes the Docker image if present
> The container won't be stopped after type `exit` in the last terminal of the workspace. Users should also use `./docker.sh stop` command on the host machine to stop and remove the container.

### Persistent Workspace
- Mount your project directory using `--mount HOST_PATH:CONTAINER_PATH`.
- By convention, use `~/projects` inside the container mapped to `./projects` on the host.
- Any files saved in `~/projects` persist between container sessions.

### Usage Examples
```bash
# Build a Docker image named "example-image"
./docker.sh build --image-name example-image
# or
./docker.sh build -i example-image

# Run the container (creates if needed), name it "example-container", mount current folder to ~/projects
./docker.sh run \
  --image-name example-image \
  --cont-name example-container \
  --mount "$(pwd):/home/$(id -un)/projects"

# Stop the running container
./docker.sh stop --cont-name example-container
# or
./docker.sh stop -c example-container

# Rebuild the image from scratch (no cache), then run the container
./docker.sh rebuild \
  --image-name example-image \
  --cont-name example-container \
  --mount "$(pwd):/home/$(id -un)/projects"

# Remove the container
./docker.sh clean_container --cont-name example-container

# Remove the image
./docker.sh clean_image --image-name example-image
```