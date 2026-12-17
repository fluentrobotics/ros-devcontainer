#! /usr/bin/env bash

set -o errexit
set -o nounset
set -o pipefail

if [[ -n "${NO_COLOR:-}" ]]; then
    YELLOW=""
    MAGENTA=""
    RESET=""
else
    YELLOW=$'\033[33m'
    MAGENTA=$'\033[35m'
    RESET=$'\033[0m'
fi


VALID_TAGS="$(basename --suffix=.Dockerfile ./*.Dockerfile | tr '\n' ' ')"
function usage_error() {
    echo "Usage: ${0} <TAG>"
    echo "<TAG> is one of:" "${VALID_TAGS[@]}"
    exit 1
}

if [[ $# != 1 ]]; then
    usage_error
fi

IMAGE_TAG=$(basename --suffix=.Dockerfile "$1")

# Check whether the user input (1) is a nonempty string and (2) matches one of
# the valid tags.
if ! [[ -n "${IMAGE_TAG}" && " ${VALID_TAGS[*]} " =~ [[:space:]]${IMAGE_TAG}[[:space:]] ]]; then
    echo "Invalid tag: '$1'"
    usage_error
fi

IMAGE_NAME="$(id --user --name)/ros:${IMAGE_TAG}"
CONTAINER_NAME="$(id --user --name)-ros-${IMAGE_TAG}"


# Check whether the Docker image is missing. `docker inspect` will exit with a
# non-zero code if the image does not exist.
if ! docker inspect "$IMAGE_NAME" &> /dev/null ; then
    # Build the image before proceeding further.
    ./build-image.sh "$IMAGE_TAG"
fi


# Additional things we need to run for GUI applications
# (doc/gui-applications.md)
xhost +local:docker > /dev/null


# Store the arguments to `docker run` in an array so we can add comments
# explaining what the arguments mean. https://stackoverflow.com/a/9522766
# Sync any changes here to devcontainer.json
args=(
    # Delete the container after it is shut down.
    --rm

    # Keep the container alive in the background.
    --detach

    --name "$CONTAINER_NAME"

    # These flags are needed for interactive shell sessions.
    --interactive
    --tty
    --env TERM=xterm-256color

    # Setting the network option to "host" allows applications in the Docker
    # container (e.g., ROS) to access the network interfaces of the host system
    # directly. We enable "host" mode because may want to communicate with a ROS
    # node somewhere across the network and it's easier to figure out IP
    # addresses this way.
    --network=host

    # Set the hostname within the Docker container to the name of the Docker
    # image we built. This is useful for quickly determining whether the active
    # terminal is tied to a shell session in this Docker container or a shell
    # session on the host.
    --add-host="$IMAGE_TAG-$(hostname --short):127.0.1.1"
    --hostname="$IMAGE_TAG-$(hostname --short)"

    # Settings for GUI applications (doc/gui-applications.md).
    --ipc=host
    --volume="/tmp/.X11-unix:/tmp/.X11-unix:ro"
    --volume="/dev/dri:/dev/dri:ro"
    --env DISPLAY="$DISPLAY"

    # User spoofing
    --group-add="sudo"
    --user="$(id -u):$(id -g)"
    --volume="/etc/group:/etc/group:ro"
    --volume="/etc/passwd:/etc/passwd:ro"
    --volume="/etc/shadow:/etc/shadow:ro"
    --volume="$HOME:$HOME"
    --workdir="$HOME"

    # For coding agent sandboxes (doc/coding-agents.md)
    --security-opt seccomp=unconfined
    --security-opt apparmor=unconfined
    --security-opt systempaths=unconfined
)

# Enable NVIDIA GPUs in the container (doc/nvidia.md)
CDI_DEVICE="nvidia.com/gpu-userns=all"
CDI_SPEC_PATH="/etc/cdi/nvidia-gpu-userns.yaml"
if DOCKER_RUNTIMES="$(docker info --format '{{json .Runtimes}}' 2>/dev/null)" && grep -q '"nvidia"' <<< "$DOCKER_RUNTIMES" || [[ -f "$CDI_SPEC_PATH" ]]; then
    USE_CDI=false
    if command -v nvidia-ctk &> /dev/null && CDI_LIST="$(nvidia-ctk cdi list 2>/dev/null)" && grep -qxF "$CDI_DEVICE" <<< "$CDI_LIST"; then
        # Lightweight staleness check against the currently loaded host NVIDIA driver.
        if [[ -r /sys/module/nvidia/version && -r "$CDI_SPEC_PATH" ]] && ! grep -qF "$(< /sys/module/nvidia/version)" "$CDI_SPEC_PATH"; then
            printf '%sWarning: %s may be out of date for host NVIDIA driver %s; falling back to --gpus=all (coding agent sandboxes may be unreliable).%s\n' \
                "$YELLOW" "$CDI_SPEC_PATH" "$(< /sys/module/nvidia/version)" "$RESET" >&2
            printf 'Re-run to update:\n\n\t%ssudo ./generate-nvidia-cdi.sh%s\n\n' \
                "$MAGENTA" "$RESET" >&2
        else
            USE_CDI=true
        fi
    else
        printf '%sWarning: CDI device %s not found; falling back to --gpus=all (coding agent sandboxes may be unreliable).%s\n' \
            "$YELLOW" "$CDI_DEVICE" "$RESET" >&2
        printf 'To enable coding agent sandboxes with NVIDIA GPUs, run:\n\n\t%ssudo ./generate-nvidia-cdi.sh%s\n\n' \
            "$MAGENTA" "$RESET" >&2
    fi

    if [[ "$USE_CDI" == true ]]; then
        args+=(
            # Force runc so a default "nvidia" runtime doesn't re-inject /proc/driver/nvidia
            --runtime=runc
            --device="$CDI_DEVICE"
            --cap-drop=MKNOD
        )
    else
        args+=(
            --gpus=all
            --env NVIDIA_DRIVER_CAPABILITIES="all"
        )
    fi
fi

# The image must come after other run args.
args+=(
    "$IMAGE_NAME"
    "$SHELL"
)

# Check whether the container is running already.
# https://stackoverflow.com/a/43723174
if ! docker container inspect -f '{{.State.Running}}' "$CONTAINER_NAME" &> /dev/null; then
    docker run "${args[@]}" > /dev/null
fi

docker exec --interactive --tty "$CONTAINER_NAME" "$SHELL"
