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

This project is provided for informational and educational purposes only.

**Use entirely at your own risk.**

The installation instructions, patches, scripts and other materials are provided "AS IS", without any warranties or guarantees of any kind, express or implied.

The author makes no guarantees regarding accuracy, completeness, functionality, compatibility, reliability, performance or suitability for any particular purpose.

The author accepts no responsibility or liability for any damage, data loss, hardware failure, software malfunction, system instability, security issues or other consequences arising from the use of, inability to use, or reliance on this project.

You are solely responsible for evaluating the risks, backing up your data and verifying all commands and modifications before executing them.

This project is an independent, unofficial community contribution. It is not affiliated with, endorsed by, or supported by the Strata project, AMD, Fedora or any other referenced organization or company.

Use of this project does not imply any warranty or support obligation from the author.
