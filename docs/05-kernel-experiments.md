# 5. Kernel experiments: a Docker-capable kernel (did not boot)

We wanted [Droidspaces](https://github.com/ravindu644/Droidspaces-OSS), which brings real containers, systemd and Docker. That needs kernel options the stock Mint kernel doesn't have. We built two kernels, and **both failed to boot**. Here is everything we learned, so whoever picks this up doesn't start from zero.

`kernel-experiments/` holds the build script, config fragment and patch from attempt 2. **Don't flash its output and expect it to boot.**

## What the stock kernel lacks

From Mint's real build config (`exynos9610-a50_core_defconfig`), compared with what Droidspaces asks for:

| Missing | Needed for |
|---|---|
| `SYSVIPC`, `POSIX_MQUEUE`, `IPC_NS` | IPC namespaces (Docker/runc always creates one), PostgreSQL shared memory in containers |
| `CGROUP_DEVICE`, `CGROUP_PIDS` | runc device and pids cgroups |
| `VETH`, `BRIDGE`, `BRIDGE_NETFILTER` | container networking |
| `NF_TABLES`, `NETFILTER_XT_MATCH_ADDRTYPE`, `IP6_NF_NAT`, `NF_NAT_IPV6`, ... | NAT for containers |
| `CFS_BANDWIDTH`, `CGROUP_NET_PRIO`, `MACVLAN` | optional extras |

Already present: `NAMESPACES`, `PID_NS`, `UTS_NS`, `NET_NS`, `OVERLAY_FS`, `SECCOMP_FILTER`. `USER_NS` is off, and we left it off.

## Trap: `/proc/config.gz` lies on Mint

`/proc/config.gz` on the running kernel claims version 4.14.113 and is missing options the kernel really has. Mint's `build.sh` sets:

```sh
export KCONFIG_BUILTINCONFIG="$BUILD_CONFIG_DIR/exynos9610-${BUILD_DEVICE_NAME}_default_defconfig"
```

That embeds Samsung's **stock** defconfig in `/proc/config.gz`; the kernel itself builds from `..._core_defconfig` plus fragments. **Check what the kernel really has by testing features** (`/proc/sysvipc`, `/proc/self/ns/ipc`, `/proc/cgroups`), not by reading `config.gz`. Tools that read `config.gz`, like Droidspaces' requirement checker, may be fooled too.

Also: Mint's real config has `CONFIG_UH` (Samsung's RKP/KDP hypervisor hooks), DEFEX and PROCA **disabled**. So Knox isn't what blocks custom kernels here.

## Attempt 1: third-party fork + BakaSU + SUSFS → bootloop

- **Source:** `Mafiadan6/android_kernel_samsung_exynos9610_mint` (`android-14.0`). It is Mint plus BakaSU (ReSukiSU) v4.2.0-rc3, a self-ported SUSFS "v2.3.0" and MountZero. The last commits were pushed within an hour on one day.
- **Plus:** our full Droidspaces fragment.
- **Result:** loop at the Samsung logo, no recovery fallback.
- **Likely cause** (found by reading the code, no panic log): the fork's `fs/open.c` and `fs/stat.c` call `ksu_handle_faccessat` / `ksu_handle_stat` with `const char __user **`. BakaSU under `CONFIG_KSU_SUSFS` defines them with `struct filename **` and dereferences `->name`. That is a userspace pointer read as a kernel struct with PAN on, which panics early. It matches [BakaSU#387](https://github.com/Baka-SU/BakaSU/issues/387). Upstream SUSFS hasn't supported 4.14 since early 2025.

**Lesson:** use the official source. Check where a kernel fork comes from before you flash it.

## Attempt 2: official FreshROMs source + official KernelSU + fragment → hang

- **Source:** [FreshROMs/android_kernel_samsung_exynos9610_mint](https://github.com/FreshROMs/android_kernel_samsung_exynos9610_mint) `android-14.0`. That is the same tree as the working Mint 1413.
- **Build:** `build.sh --device a50 -v oneui -a 11 -k`. Use `-a 11` because Fresh runs the **Android 11 vendor** (Mali `BIFROST_R26P0_R`); `-a 12` targets a different Mali driver. `-k` adds the repo's own pinned rsuntk KernelSU.
- **Plus:** a smaller fragment ([`mint_droidspaces.config`](../kernel-experiments/mint_droidspaces.config): IPC, cgroups, veth/bridge, NAT; no `CFS_BANDWIDTH`, no `MACVLAN`, no `USER_NS`), merged last via `merge_config`, and Droidspaces' cgroup-prefix patch.
- **Verified in the output `.config`:** all requested options = y, `KSU=y`, no SUSFS, `UH` off, Mali r26p0, `KNOX_NCM`. The DTB was byte-identical to Fresh's.
- **Result:** stuck at the Samsung logo. No adb, and no `init_fatal_reboot_target` reboot into recovery, so the kernel itself panics or hangs early.
- **Cause: unknown.** We didn't capture a log.

### If you want to continue: do it in this order

1. **Get the panic log.** Mint has `PSTORE_RAM`, `PSTORE_CONSOLE` and `SEC_DEBUG`. Right after the loop, boot into **TWRP** (not Android, which would overwrite it) and pull `/sys/fs/pstore/console-ramoops*` and `/proc/last_kmsg`. We couldn't get into TWRP from the loop in time. Download Mode was much easier; see [doc 6](06-unbrick-download-mode.md).
2. **Bisect.** Build the official source with *no changes* in your environment and flash it. If that hangs too, the problem is the build environment (toolchain, host, Docker), not the options. Both of our failed builds came from the same environment.
3. Then add the options in small groups: IPC first (`SYSVIPC POSIX_MQUEUE IPC_NS`), then cgroups, then networking.

### Build environment notes

- The toolchain is **x86_64-only** (Proton clang 13 from `gitlab.com/TenSeventy7/exynos9610_toolchains_fresh`). On Apple Silicon, run Docker with `--platform linux/amd64`. A full build took about 40 minutes under emulation with 12 CPUs and 21 GB RAM given to Docker. With less memory, the link step was killed (exit 137).
- Use **ubuntu:22.04**. On Debian bookworm, the toolchain's old `ld` fails with `unknown type [0x13] section .relr.dyn`.
- Install `python-is-python3`, or `dtbo` generation fails with `python: not found`.
- Clone into a **case-sensitive** filesystem. The source has `xt_TCPMSS.c` and `xt_tcpmss.c`; macOS's default APFS is case-insensitive. We used a Docker volume.
- KernelSU computes its version from git history. Run `git -C KernelSU fetch --unshallow`, or the manager reports a tiny or garbage version.

```bash
cd kernel-experiments
docker volume create a50src
docker run --rm --platform linux/amd64 -e DEBIAN_FRONTEND=noninteractive \
  -v a50src:/src -v "$PWD":/work ubuntu:22.04 \
  bash /work/build-official.sh -v oneui -a 11 -k > build.log 2>&1
# -> out/MintBeta-*.zip (AnyKernel3; writes boot + dtb)
```

Before flashing anything you built: **back up `boot`, and know how to restore it from Download Mode.**
