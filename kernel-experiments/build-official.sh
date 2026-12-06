#!/usr/bin/env bash
# EXPERIMENTAL - THIS BUILD DID NOT BOOT on our A50 (hung at the Samsung logo). See docs/05-kernel-experiments.md.
# Official FreshROMs Mint (same source as Fresh's working Mint 1413) + its own rsuntk KernelSU (-k)
# + a Droidspaces config fragment + the Droidspaces cgroup prefix patch.
# Run from this folder (x86_64 toolchain, so amd64 even on Apple Silicon):
#   docker run --rm --platform linux/amd64 -e DEBIAN_FRONTEND=noninteractive -v a50src:/src -v "$PWD":/work \
#     ubuntu:22.04 bash /work/build-official.sh -v oneui -a 11 -k > build.log 2>&1
set -euo pipefail
apt-get update -qq && apt-get install -y -qq git make bc bison flex cpio zip bzip2 python3 python-is-python3 \
  libssl-dev libelf-dev lib32stdc++6 libc6-dev-i386 libncurses5 jq ca-certificates patch curl kmod >/dev/null
git config --global --add safe.directory '*'
cd /src
[ -d official/.git ] || git clone -q --depth 1 -b android-14.0 https://github.com/FreshROMs/android_kernel_samsung_exynos9610_mint official
cd official
git reset -q --hard && git clean -qfdx -e toolchain -e KernelSU
git submodule update -q --init --recursive
git -C KernelSU fetch -q --unshallow 2>/dev/null || true
echo "source: $(git log --oneline -1)"
echo "KernelSU: $(git -C KernelSU describe --tags --always) commits=$(git -C KernelSU rev-list --count HEAD)"
cp /work/mint_droidspaces.config kernel/configs/mint_droidspaces.config
patch -p1 -f < /work/patches/02.fix_cgroup_file_prefix.patch
# merge our fragment last, right before the build
grep -q 'merge_config droidspaces' build.sh || sed -i 's/^# Build Mint$/merge_config droidspaces\n# Build Mint/' build.sh
grep -n 'merge_config droidspaces' build.sh
bash ./build.sh --device a50 "$@"
mkdir -p /work/out && cp -v out/*.zip .config /work/out/
