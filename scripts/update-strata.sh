#!/usr/bin/env bash
set -Eeuo pipefail

REPO="$HOME/Strata"
LOCAL="$HOME/Strata-local"

FEDORA_PATCH="$LOCAL/fedora-gfx1103.patch"
GENERATE_PATCH="$LOCAL/generate-percent.patch"

die() {
    echo
    echo "[FEL] $*" >&2
    exit 1
}

cd "$REPO" || die "Hittar inte $REPO"

[[ -d .git ]] || die "Strata-katalogen är inte ett Git-repository"
[[ -f "$FEDORA_PATCH" ]] || die "Fedora-patchen saknas"
[[ -f "$GENERATE_PATCH" ]] || die "Generate-patchen saknas"

command -v git >/dev/null || die "Git saknas"

TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

echo "=== Strata updater ==="

# Kontrollera att inga ändringar är staged.
git diff --cached --quiet ||
    die "Det finns staged ändringar. Hantera dessa först."

# Kontrollera att inga okända filer finns i repositoryt.
UNTRACKED="$(git ls-files --others --exclude-standard)"
[[ -z "$UNTRACKED" ]] ||
    die "Otrackade filer finns i repositoryt:\n$UNTRACKED"

# Kontrollera att eventuella lokala ändringar endast är våra patchar.
CHANGED="$(git diff --name-only)"

while IFS= read -r file; do
    [[ -z "$file" ]] && continue
    case "$file" in
        terminal/setup.py|engine/src/program/generate.cpp) ;;
        *) die "Oväntad lokal ändring: $file" ;;
    esac
done <<< "$CHANGED"

# Kontrollera att befintliga ändringar exakt motsvarar våra patchar.
check_patch_state() {
    local file="$1"
    local patch="$2"

    git diff -- "$file" > "$TMP"

    if cmp -s "$TMP" "$patch"; then
        echo "  [ok] $file: lokal patch aktiv"
        return 0
    elif [[ ! -s "$TMP" ]]; then
        echo "  [ok] $file: ren"
        return 1
    else
        die "Lokala ändringar i $file avviker från vår sparade patch."
    fi
}

FEDORA_ACTIVE=0
GENERATE_ACTIVE=0

if check_patch_state terminal/setup.py "$FEDORA_PATCH"; then
    FEDORA_ACTIVE=1
fi

if check_patch_state engine/src/program/generate.cpp "$GENERATE_PATCH"; then
    GENERATE_ACTIVE=1
fi

# Ta bort våra lokala patchar före Git-uppdateringen.
if (( GENERATE_ACTIVE )); then
    git apply --reverse --check "$GENERATE_PATCH" ||
        die "Kan inte återställa generate-percent-patchen."
    git apply --reverse "$GENERATE_PATCH"
fi

if (( FEDORA_ACTIVE )); then
    git apply --reverse --check "$FEDORA_PATCH" ||
        die "Kan inte återställa Fedora-patchen."
    git apply --reverse "$FEDORA_PATCH"
fi

git diff --quiet ||
    die "Repositoryt blev inte rent efter att patcharna återställts."

echo
echo "=== Hämtar senaste Strata ==="

git pull --ff-only ||
    die "Git-uppdateringen misslyckades."

# Applicera patch om den inte redan finns officiellt.
apply_patch() {
    local patch="$1"
    local description="$2"

    if git apply --check "$patch" 2>/dev/null; then
        git apply "$patch"
        echo "  [ok] Applicerade $description"
    else
        echo "  [!] Patchen kunde inte appliceras direkt."
        return 1
    fi
}

echo
echo "=== Fedora gfx1103 ==="

if ! apply_patch "$FEDORA_PATCH" "Fedora gfx1103"; then
    if grep -Fq 'def rocm_bitcode(root: Path)' terminal/setup.py &&
       grep -Fq 'def rocm_hip_flags(root: Path, bitcode: Path)' terminal/setup.py &&
       grep -Fq 'rocm_hip_flags(root, bitcode)' terminal/setup.py; then
        echo "  [ok] Fedora-stödet finns redan officiellt."
    else
        die "Fedora-patchen passar inte längre. Kontrollera terminal/setup.py."
    fi
fi

echo
echo "=== Generate.cpp ==="

if ! apply_patch "$GENERATE_PATCH" "generate-percent"; then
    if grep -Fq 'Decode about 3%% slower with the model mostly cached' \
        engine/src/program/generate.cpp; then
        echo "  [ok] generate.cpp-ändringen finns redan officiellt."
    else
        die "Generate-patchen passar inte längre. Kontrollera generate.cpp."
    fi
fi

echo
echo "=== Kör Stratas uppdatering ==="

export STRATA_EXPERIMENTAL_GFX1103=1

./setup.sh --update ||
    die "Stratas uppdatering eller engine-kompilering misslyckades."

echo
echo "=== Uppdatering klar ==="
echo "Strata: $(git rev-parse --short HEAD)"
echo "Lokala Fedora-anpassningar är bevarade."
