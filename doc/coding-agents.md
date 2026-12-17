# Coding Agent Sandboxes

Coding agents run shell commands inside unprivileged Linux namespaces to provide
per-command sandboxing. Docker's default container confinement blocks several
primitives needed by these sandboxes, most notably the creation of unprivileged
user namespaces and mounting of a fresh `/proc` inside a nested PID namespace.

## Host Requirements

Verify the following kernel settings on the **host**:

```shell
sysctl -e user.max_user_namespaces \
  kernel.unprivileged_userns_clone \
  kernel.apparmor_restrict_unprivileged_userns
```

Expected values (if present):

- `user.max_user_namespaces` > `0`
- `kernel.unprivileged_userns_clone` = `1`
- `kernel.apparmor_restrict_unprivileged_userns` = `0` (Ubuntu 24.04+ and Ubuntu
  22.04 HWE 6.5+ kernels)

To persist changes on the host, add the needed settings to a file under
`/etc/sysctl.d/` (for example `/etc/sysctl.d/99-userns.conf`) and run
`sudo sysctl --system`.

## Docker Configuration

The following flags are set in [enter-container.sh](../enter-container.sh) and
[devcontainer.json](../devcontainer.json):

- `--security-opt seccomp=unconfined`: Allows `unshare`, `mount`, and
  `pivot_root`.
- `--security-opt apparmor=unconfined`: Prevents Docker's default AppArmor
  profile from denying `mount` and `userns`.
- `--security-opt systempaths=unconfined`: Disables Docker's default masked and
  read-only mounts under `/proc` and `/sys`. The Linux kernel refuses to let an
  unprivileged user namespace mount `/proc` if locked child mounts exist under
  `/proc`.

## Verification

Inside the container, confirm there are no sub-mounts under `/proc` and that an
unprivileged user+PID namespace can mount `/proc`:

```shell
# Should print only a single /proc line (if more than one, check doc/nvidia.md)
grep ' /proc' /proc/self/mountinfo

# Should print: sandbox-ok (uid=0, pid=1)
unshare --user --map-root-user --mount --pid --fork --net --mount-proc -- \
  sh -c 'echo "sandbox-ok (uid=$(id -u), pid=$$)"'
```
