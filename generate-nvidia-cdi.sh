#! /usr/bin/env bash

# Generate an NVIDIA CDI spec compatible with unprivileged user namespaces
# (kind: nvidia.com/gpu-userns, without the disable-device-node-modification hook).

set -o errexit
set -o nounset
set -o pipefail

CDI_CLASS="gpu-userns"
CDI_DEVICE="nvidia.com/${CDI_CLASS}=all"
OUTPUT="/etc/cdi/nvidia-${CDI_CLASS}.yaml"

if ! command -v nvidia-ctk &> /dev/null; then
    echo "Error: nvidia-ctk is not installed. See doc/nvidia.md for setup instructions." >&2
    exit 1
fi

if [[ $EUID -ne 0 ]]; then
    echo "Error: Must be run as root to write ${OUTPUT}." >&2
    echo "Re-run with: sudo ${0}" >&2
    exit 1
fi

# Ensure nvidia-uvm is loaded so /dev/nvidia-uvm is included in the generated spec.
if [[ ! -e /dev/nvidia-uvm ]]; then
    if command -v nvidia-modprobe &> /dev/null; then
        nvidia-modprobe -u -c=0
    fi
    if [[ ! -e /dev/nvidia-uvm ]]; then
        echo "Warning: /dev/nvidia-uvm not found; CUDA may fail inside the container." >&2
    fi
fi

nvidia-ctk cdi generate \
    --class="$CDI_CLASS" \
    --disable-hook=disable-device-node-modification \
    --output="$OUTPUT"

if ! CDI_LIST="$(nvidia-ctk cdi list)" || ! grep -qxF "$CDI_DEVICE" <<< "$CDI_LIST"; then
    echo "Error: '${CDI_DEVICE}' was not listed by 'nvidia-ctk cdi list'." >&2
    exit 1
fi
