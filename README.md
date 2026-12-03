# Strata on Radeon 780M – Fedora 45

Installation guide and Fedora-specific patches for running
[Strata](https://github.com/Niko1221/Strata) on AMD Ryzen 7 PRO 8845HS
with Radeon 780M (gfx1103) integrated graphics.

The project contains:

- `Strata-on-Radeon-780M.md` – installation guide for Fedora 45.
- `patches/fedora-gfx1103.patch` – Fedora-specific HIP/ROCm build fix.
- `patches/generate-percent.patch` – small fix for a build-related help string.
- `scripts/update-strata.sh` – helper script for updating Strata while preserving local patches.

## Important

These modifications are intended for the Strata version documented in the
installation guide. Check the guide for the tested commit and compatibility
details before applying the patches.

This is an unofficial community guide and is not affiliated with the Strata
project.

## Installation

See [Strata on Radeon 780M – Fedora 45](Strata-on-Radeon-780M.md).

## Disclaimer

Use at your own risk. Hardware, Fedora, ROCm and Strata updates may affect
compatibility.
