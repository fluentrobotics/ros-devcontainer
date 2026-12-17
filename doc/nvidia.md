# Using NVIDIA GPUs in Docker

This document outlines how to enable the CUDA runtime inside Docker on computers
with NVIDIA GPUs.

## Install NVIDIA Drivers on the Host System

If NVIDIA drivers have not been installed yet, follow the instructions from
[Ubuntu][ubuntu-nvidia-install] to install the latest stable NVIDIA Driver
version (`nvidia-driver-580` as of Jul. 2026) on the host.

Read through the section named "The recommended way (ubuntu-drivers tool)". The
command that you end up running should be:

```shell
sudo ubuntu-drivers install nvidia:580
```

After the drivers are done installing on the host (this might take some time and
require a reboot), you should be able to run the `nvidia-smi` command in a
terminal to obtain output that resembles below:

```shell
$ nvidia-smi
+-----------------------------------------------------------------------------------------+
| NVIDIA-SMI 580.159.03             Driver Version: 580.159.03     CUDA Version: 13.0     |
+-----------------------------------------+------------------------+----------------------+
| GPU  Name                 Persistence-M | Bus-Id          Disp.A | Volatile Uncorr. ECC |
| Fan  Temp   Perf          Pwr:Usage/Cap |           Memory-Usage | GPU-Util  Compute M. |
|                                         |                        |               MIG M. |
|=========================================+========================+======================|
|   0  NVIDIA GeForce RTX 4090        Off |   00000000:01:00.0  On |                  Off |
|  0%   38C    P8             12W /  450W |     207MiB /  24564MiB |      0%      Default |
|                                         |                        |                  N/A |
+-----------------------------------------+------------------------+----------------------+

+-----------------------------------------------------------------------------------------+
| Processes:                                                                              |
|  GPU   GI   CI              PID   Type   Process name                        GPU Memory |
|        ID   ID                                                               Usage      |
|=========================================================================================|
+-----------------------------------------------------------------------------------------+
```

[ubuntu-nvidia-install]: https://ubuntu.com/server/docs/how-to/graphics/install-nvidia-drivers/

## Install the `nvidia-container-toolkit`

Follow the sections "Installation->With `apt`: Ubuntu, Debian" and
"Configuration->Configuring Docker" from [NVIDIA][nvidia-toolkit] to install the
`nvidia-container-toolkit`.

Afterwards, follow "Running a Sample Workload with Docker" from the [next
page][sample-workload] in the documentation. The output should be essentially
identical to the result of running `nvidia-smi` on the host.

[nvidia-toolkit]: https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html
[sample-workload]: https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/sample-workload.html

## CDI Setup for Coding Agent Sandboxes

By default, NVIDIA's container injection adds a mount under `/proc/driver/nvidia`
(via `libnvidia-container` with `--gpus=all`, or the
`disable-device-node-modification` hook in CDI). Because locked child mounts
under `/proc` cause the Linux kernel to reject mounting a new `/proc` inside an
unprivileged user namespace, the default setup breaks nested command sandboxes
(see [Coding Agents](coding-agents.md)).

To enable both NVIDIA GPUs and coding agent sandboxes, generate the custom CDI
spec with:

```shell
sudo ./generate-nvidia-cdi.sh
```

This creates a CDI spec with the `disable-device-node-modification` hook
disabled (leaving the default `nvidia.com/gpu` spec untouched for other
containers). That hook normally sets `ModifyDeviceFiles: 0` so NVIDIA user-space
tools do not create or `chmod` `/dev/nvidia*` nodes; dropping `CAP_MKNOD`
substitutes for it, while Docker's device cgroup limits access to the injected
device nodes.

> [!NOTE]
> After upgrading the host NVIDIA driver or container toolkit, re-run
> `sudo ./generate-nvidia-cdi.sh` so the CDI spec stays in sync with the
> installed driver libraries.

## Configuring the Container

[enter-container.sh](../enter-container.sh) automatically detects NVIDIA GPU
support:

- Uses the custom CDI spec if it exists and matches the host driver.
- Otherwise, prints a warning and falls back to `--gpus=all` (GPUs will work,
  but coding agent sandboxes may be unavailable).

For VS Code Dev Containers, uncomment the NVIDIA GPU flags in
[devcontainer.json](../devcontainer.json).

If the container is currently running, it will need to be stopped for this
change to take effect.

```shell
# Example
docker stop -t 0 username-ros-jazzy
```

This should be sufficient for most workflows (e.g., PyTorch). However, if your
workflow needs CUDA Development tools (e.g., `nvcc`), use one of the images
ending in `-cuXYZ`.

```shell
# Example
./build-image.sh jazzy-cu128
./enter-container.sh jazzy-cu128
```
