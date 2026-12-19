FROM osrf/ros:jazzy-desktop-full

ARG DEBIAN_FRONTEND=noninteractive
ENV TZ=America/Detroit

# Install commonly-used development tools.
RUN apt-get update && apt-get install --yes \
    build-essential \
    clang \
    clang-20 \
    clangd-20 \
    clang-format \
    cmake \
    g++ \
    gdb \
    git \
    nano \
    ninja-build \
    valgrind \
    vim

# Install commonly-used Python tools.
RUN apt-get update && apt-get install --yes \
    python-is-python3 \
    python3-pip \
    python3-venv
RUN pip3 install --break-system-packages --upgrade uv

# Install commonly-used command-line tools.
RUN apt-get update && apt-get install --yes \
    curl \
    ffmpeg \
    iproute2 \
    iputils-ping \
    jq \
    less \
    mesa-utils \
    net-tools \
    parallel \
    rsync \
    software-properties-common \
    tmux \
    tree \
    unzip \
    usbutils \
    wget \
    xxhash \
    zip \
    zsh \
    zstd

# "Nimbus Roman" font for IEEE LaTeX figures.
RUN apt-get update && apt-get install --yes fonts-urw-base35

# Neobotix + UR workflows
RUN apt-get update && apt-get install --yes \
    ros-jazzy-cyclonedds \
    ros-jazzy-rmw-cyclonedds-cpp \
    "ros-jazzy-ur-*" \
    ros-jazzy-ros2controlcli \
    ros-jazzy-moveit \
    ros-jazzy-rosbridge-suite

# Allow sudo inside the container
RUN apt-get update && apt-get install --yes sudo

# Coding agent sandboxing
RUN apt-get update && apt-get install --yes bubblewrap socat

# Devcontainer: create a user matching the host user so `docker exec -u <user>`
# resolves from the image's /etc/passwd. Kept at the end so earlier layers
# remain cached across users on multi-user machines.
ARG USERNAME=ubuntu
ARG USER_UID=1000
ARG USER_GID=1000
RUN (! id ubuntu > /dev/null 2>&1 || userdel --remove ubuntu) \
    && (getent group "$USER_GID" > /dev/null || groupadd --gid "$USER_GID" "$USERNAME") \
    && useradd --no-log-init --uid "$USER_UID" --gid "$USER_GID" --groups sudo --create-home --shell /bin/bash "$USERNAME"
