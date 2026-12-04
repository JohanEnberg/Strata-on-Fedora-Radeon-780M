
**Installation guide – experimental gfx1103 build**

|Component|Configuration|
|---|---|
|Operating system|Fedora 45, clean installation|
|CPU|AMD Ryzen 7 PRO 8845HS|
|GPU|AMD Radeon 780M, gfx1103|
|Memory|64 GB DDR5|
|GPU backend|AMD HIP / ROCm|
|Strata repository|[https://github.com/Niko1221/Strata.git](https://github.com/Niko1221/Strata.git)|
|Strata revision|`v0.2.24-1-g03bb4f48b`|
|Model|Qwen3.8-Flash-Next GSQ-RCO Q2_0|

This guide describes a source-based installation of Strata, using the same Fedora-specific adjustments as a working installation on identical hardware.

**Important:** Radeon 780M support is experimental. The installation has been tested on one system, but not independently validated by the Strata maintainers. GPU resets and other stability issues are possible.

---

## 1. Prepare Fedora

Install Fedora 45 and complete the initial system configuration.

Update the system:

```
sudo dnf upgrade --refresh
sudo reboot
```

After reboot, verify the operating system and kernel:

```
cat /etc/fedora-release
uname -r
```

## 2. Configure the AMD GPU kernel parameter

The Radeon 780M requires the following kernel parameter for the gfx1103 hipBLASLt tuning-table configuration:

```
amdgpu.cwsr_enable=0
```

Without this parameter, hipBLASLt initialization can cause a KFD/MES GPU reset.

On Fedora, use `grubby` to add the parameter to all installed kernel entries:

```
sudo grubby --update-kernel=ALL --args="amdgpu.cwsr_enable=0"
```

Verify the configuration:

```
sudo grubby --info=ALL | grep args
```

Reboot:

```
sudo reboot
```

After reboot, verify that the parameter is active:

```
cat /proc/cmdline
```

The output should contain:

```
amdgpu.cwsr_enable=0
```

## 3. Install development tools and ROCm/HIP

Install the compiler, build tools and AMD development libraries:

```
sudo dnf install \
  git \
  gcc-c++ \
  cmake \
  ninja-build \
  python3 \
  python3-pip \
  rocminfo \
  rocm-hip-devel \
  rocm-clang-devel \
  rocm-device-libs \
  hipcc \
  hipblas-devel \
  hipblaslt-devel \
  rocblas-devel
```

The Fedora ROCm packages use a different directory layout from AMD's standard `/opt/rocm` installation.

On the reference system, ROCm is installed under `/usr`.

### 3.1 Verify the GPU

Run:

```
rocminfo | grep -E 'Name:|gfx'
```

The GPU should be identified as:

```
gfx1103
```

Check the HIP compiler:

```
hipcc --version
```

Check the compiler location:

```
ls -l /usr/lib64/rocm/llvm/bin/clang++
```

Check the AMD device bitcode directory:

```
ls /usr/lib64/rocm/llvm/lib/clang/22/lib/amdgcn/bitcode
```

The reference installation uses:

```
HIP compiler:
/usr/lib64/rocm/llvm/bin/clang++

Clang resource directory:
/usr/lib64/rocm/llvm/lib/clang/22

AMD bitcode:
/usr/lib64/rocm/llvm/lib/clang/22/lib/amdgcn/bitcode
```

The exact Clang version may differ if Fedora updates its ROCm packages. Do not assume that the version number will always be 22.

### 3.2 Check GPU permissions

Check access to the AMD GPU devices:

```
ls -l /dev/kfd
id -nG
```

If the user does not have access through the appropriate device groups, check Fedora's `render` and `video` group permissions and log out and back in after any group changes.

## 4. Check available GPU memory (GTT)

The Radeon 780M is an integrated GPU. It uses shared system memory rather than dedicated VRAM.

Check the current TTM limit:

```
cat /sys/module/ttm/parameters/pages_limit
```

Check the GTT memory reported by the AMD driver:

```
journalctl -b -k | grep 'GTT memory ready'
```

The reference installation reported:

```
8992388
35126M of GTT memory ready
```

The TTM limit is expressed in 4 KiB pages.

The reference system did not have a manually configured `ttm.pages_limit` setting. Leave the kernel's default setting unchanged initially.

**Important:** Strata's Radeon 780M documentation notes that Q2_0 models can require a larger GTT allocation. The setup program does not change host kernel settings. If Strata reports insufficient shared GPU memory, investigate the GTT allocation before increasing model size or context.

Do not copy the reference system's numerical TTM value blindly. The available RAM and BIOS memory configuration differ between machines.

## 5. Clone the Strata repository

Clone the official repository:

```
git clone https://github.com/Niko1221/Strata.git ~/Strata
cd ~/Strata
```

Check out the tested revision:

```
git checkout 03bb4f48b
```

Verify the revision:

```
git describe --tags --always
```

Expected output:

```
v0.2.24-1-g03bb4f48b
```

This revision is important because the Fedora-specific patch described below was developed and tested against this source version.

## 6. Apply the Fedora-specific HIP patch

The standard Strata setup script does not correctly identify Fedora's Clang resource bitcode directory in this version.

There is also an issue caused by adding `/usr/include` as an extra system include directory. On Fedora, this can cause Clang to fail to locate `math.h` through its C++ wrapper headers.

A local patch was developed to correct both issues.

The patch:

- Detects Fedora's ROCm Clang compiler location.
    
- Finds the actual AMD bitcode directory through Clang's resource directory.
    
- Avoids adding `/usr/include` as an unnecessary extra include directory.
    
- Applies the same correction to both the HIP engine and HIP vision-reader build.
    

### 6.1 Copy the patch from the reference installation

The patch is not part of the upstream repository.

Copy this file from the already working computer:

```
~/Strata-local/fedora-gfx1103.patch
```

Place it on the new computer at:

```
~/Strata-local/fedora-gfx1103.patch
```

Create the directory if necessary:

```
mkdir -p ~/Strata-local
```

For example, transfer the patch over SSH using `rsync` from the reference computer:

```
rsync -avh --progress \
  ~/Strata-local/fedora-gfx1103.patch \
  username@new-computer:~/Strata-local/
```

Replace `username` and `new-computer` with the appropriate SSH username and hostname.

### 6.2 Check and apply the patch

On the new computer:

```
cd ~/Strata

git apply --check ~/Strata-local/fedora-gfx1103.patch
```

If the check succeeds, apply it:

```
git apply ~/Strata-local/fedora-gfx1103.patch
```

Verify the change:

```
git diff --check
git diff -- terminal/setup.py
```

The patch must be applied before running the Strata setup script.

## 7. Prepare the model storage directory

Strata stores its model data separately from the source checkout.

The expected directory structure is:

```
~/Strata/
~/Strata-data/
    models/
    packs/
```

Create the data directory:

```
mkdir -p ~/Strata-data
```

There are two ways to obtain the model files.

### Option A – Download the model through Strata

This is the recommended method for a completely new installation.

Strata's setup program includes a model selector. It checks the local data directory and downloads missing model files from Hugging Face.

The reference model is:

**Qwen3.8-Flash-Next GSQ-RCO Q2_0**

The model consists of the GGUF files and a prepared Strata model pack.

Allow at least 120 GB of free disk space for the model, preparation files and temporary storage. An NVMe SSD is strongly recommended.

### Option B – Copy an existing model installation

If the model has already been downloaded on another computer, the entire data directory can be copied.

Copy:

```
~/Strata-data/
```

to the same location on the new computer.

For example:

```
rsync -avh --progress \
  /home/username/Strata-data/ \
  newuser@new-computer:/home/newuser/Strata-data/
```

Copy the complete directory, including both `models` and `packs`.

The setup program will detect the existing files when the same model is selected and will not need to download them again.

The reference Q2_0 installation occupies approximately:

|Directory|Approximate size|
|---|---|
|`packs/q2_0/`|38 GB|
|`models/Q2_0/`|62 GB|
|Total|100 GB|

The exact size may change with future model revisions.

## 8. Install and build Strata

Radeon 780M support is experimental and requires the gfx1103 opt-in.

Set the environment variable:

```
export STRATA_EXPERIMENTAL_GFX1103=1
```

This variable enables the experimental gfx1103 target in the setup program.

Start the installation:

```
cd ~/Strata
./setup.sh
```

The setup program will:

1. Detect the hardware and available memory.
    
2. Identify the AMD GPU.
    
3. Select the HIP backend.
    
4. Prepare the Python environment.
    
5. Compile the Strata engine for gfx1103.
    
6. Ask which model and settings to use.
    
7. Download or reuse the selected model files.
    
8. Prepare the model and associated components.
    
9. Generate the run configuration and start the model.
    

Select Qwen3.8-Flash-Next and Q2_0 when prompted.

The first installation can take considerable time, especially while downloading the model and compiling the engine.

Keep the terminal open until setup has completed.

### 8.1 What happens during compilation

The engine is compiled locally for the Radeon 780M.

The Fedora-specific patch ensures that CMake receives the correct compiler, ROCm root and device bitcode directory.

The build uses:

```
Architecture: gfx1103
Backend: HIP
Compiler: ROCm Clang
Build system: CMake and Ninja
```

The setup program handles the actual CMake configuration and compilation.

### 8.2 Register a locally built Strata engine

When the Strata engine has been built locally, it can be registered with the component manager instead of relying on a downloaded/prebuilt component.

This was tested with the newer Strata 0.2.25 build. From that installation, register the local engine directory:

```
strata components add-build ~/Strata-0.2.25-build/terminal/engine
```

The argument is the **engine directory**, not the executable file itself. In this build, the directory contains the `strata` executable and its `BUILD.json` metadata.

Check the registered engines:

```
strata components engines
```

Then run the component diagnostics:

```
strata doctor
```

On the reference system, the locally built HIP engine was registered as:

```
0.1.73-linux-x86_64-hip-local
```

The engine list also showed the other installed local HIP build (`0.1.72`). The doctor check reported:

```
ok terminal_cli
ok monitor_tui
```

**Version note:** `strata components add-build` is the component-manager workflow verified with the newer 0.2.25 installation. The guide's pinned source revision (`03bb4f48b`) predates that test, so do not assume the same subcommand is available when following only the older pinned checkout. Use the CLI from the newer installation for this registration step.

### 8.3 Separate standalone Inkling2 build (optional)

The Inkling2 engine was also compiled separately from the Strata repository, in an isolated Git worktree. This is a separate shape engine (`strata-inkling`), not the main Strata executable registered in the previous section.

Create an isolated worktree for the tested pull request:

```
cd ~/Strata
git worktree add --detach ~/Strata-inkling-780m origin/pr-7446
```

Configure a standalone HIP build specifically for gfx1103:

```
cd ~/Strata-inkling-780m

cmake -S engine/src/inkling2 \
  -B build-inkling-780m \
  -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DSTRATA_ENABLE_HIP=ON \
  -DSTRATA_ENABLE_CUDA=OFF \
  -DSTRATA_HIP_ARCHS=gfx1103 \
  -DSTRATA_HIP_CXX="$(command -v hipcc)"
```

Compile the executable:

```
cmake --build build-inkling-780m -j 8
```

The resulting executable is:

```
~/Strata-inkling-780m/build-inkling-780m/strata-inkling
```

Check that the binary can load its runtime libraries:

```
ldd build-inkling-780m/strata-inkling
```

Run the model self-check:

```
./build-inkling-780m/strata-inkling \
  --selfcheck \
  --native ~/Strata-data/models/inkling-2-mini/Inkling-2-Mini-SQv2-20.strata
```

The reference build passed this self-check on the Radeon 780M (`gfx1103`).

**Important distinction:** this standalone `strata-inkling` build was built and tested separately. The `strata components add-build` command above registered the main Strata HIP engine in `terminal/engine`; it was not used to register the standalone Inkling2 executable.

## 9. Start Strata

After installation, Strata generates a model-specific run script.

Use the generated run script to start the model again after a reboot.

The default local web interface is:

```
http://127.0.0.1:8080
```

The server also provides OpenAI-compatible and Anthropic-compatible API endpoints.

Keep the terminal open while the engine is running.

## 10. Radeon 780M-specific recommendations

The following precautions are important for stability.

### 10.1 Do not force GPU arena registration

The Radeon 780M uses unified memory (UMA).

Do not force expert arena registration through these experimental variables:

```
STRATA_ARENA_PIN_GIB
STRATA_UMA_REGISTER=1
```

Keep the default unregistered configuration.

The reference installation also used:

```
export STRATA_NO_ARENA_THP=1
```

This setting should be retained when reproducing the reference configuration.

### 10.2 GPU resets

The Radeon 780M can occasionally experience KFD/MES GPU resets under memory pressure.

If a reset occurs, the current request may fail even if the engine recovers.

Avoid terminating the Strata process while a request is running.

### 10.3 Start with conservative settings

Start with the model and context settings recommended by the setup program.

Do not immediately enable additional experimental memory-management or GPU registration settings.

Increase context size only after verifying that the model runs reliably.

## 11. Updating Strata

The reference installation uses a custom update script to preserve the Fedora-specific changes.

Copy these files from the reference computer:

```
~/Strata-local/update-strata.sh
~/Strata-local/fedora-gfx1103.patch
~/Strata-local/generate-percent.patch
```

The `generate-percent.patch` file preserves a separate local correction to a help string in `engine/src/program/generate.cpp`. It is not required for the initial HIP build, but the custom updater expects it.

Make the updater executable:

```
chmod +x ~/Strata-local/update-strata.sh
```

Run the update:

```
~/Strata-local/update-strata.sh
```

The script:

- Checks the repository and local modifications.
    
- Retrieves upstream changes.
    
- Preserves or reapplies the Fedora-specific patch.
    
- Preserves the local `generate.cpp` correction.
    
- Runs the Strata update process.
    

The updater has been tested successfully on the reference installation. It is a local maintenance script, not an official Strata component. Keep copies of the patch files and inspect any errors rather than assuming an interrupted update completed successfully.

## 12. Useful diagnostic commands

### GPU identification

```
rocminfo | grep -E 'Name:|gfx'
```

### HIP compiler

```
hipcc --version
```

### Kernel parameters

```
cat /proc/cmdline
```

### GTT allocation

```
cat /sys/module/ttm/parameters/pages_limit
journalctl -b -k | grep 'GTT memory ready'
```

### Strata version

```
git -C ~/Strata describe --tags --always
```

### Repository status

```
git -C ~/Strata status --short
```

### Check local Fedora patch

```
git -C ~/Strata diff --check
git -C ~/Strata diff -- terminal/setup.py
```

---

## Reference documentation

- Strata repository: [https://github.com/Niko1221/Strata](https://github.com/Niko1221/Strata)
    
- Radeon 780M guide: [https://github.com/Niko1221/Strata/blob/03bb4f48b/docs/RADEON_780M.md](https://github.com/Niko1221/Strata/blob/03bb4f48b/docs/RADEON_780M.md)
    
- AMD HIP guide: [https://github.com/Niko1221/Strata/blob/03bb4f48b/docs/AMD_HIP.md](https://github.com/Niko1221/Strata/blob/03bb4f48b/docs/AMD_HIP.md)
    
- Source installation: [https://github.com/Niko1221/Strata/blob/03bb4f48b/docs/SOURCE_INSTALL.md](https://github.com/Niko1221/Strata/blob/03bb4f48b/docs/SOURCE_INSTALL.md)
    
- Fedora ROCm packages: [https://packages.fedoraproject.org/](https://packages.fedoraproject.org/)
    

## Installation status and limitations

This guide is based on a working Fedora 45 installation using the same CPU and GPU.

The following have been verified on the reference system:

- Fedora ROCm compiler location and bitcode directory.
    
- HIP compilation for gfx1103.
    
- The Fedora-specific CMake patch.
    
- Strata version `03bb4f48b`.
    
- Model download and reuse through `Strata-data`.
    
- Running Qwen3.8-Flash-Next GSQ-RCO Q2_0.
    

The complete process has not yet been repeated from a clean Fedora installation on the second computer. In particular, the GTT allocation and stability under the 64 GB memory configuration must be checked on that machine.

Radeon 780M support remains experimental.