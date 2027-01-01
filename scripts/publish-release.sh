#!/usr/bin/env bash
# Called only by the release job, after both platform jobs pass.
set -euo pipefail

: "${GITHUB_REPOSITORY:?}" "${GITHUB_SHA:?}" "${GITHUB_RUN_ID:?}"
[[ "${GITHUB_REF:-}" == refs/heads/main ]] || { echo "Ref is not main; skipping release."; exit 0; }

version="$(python3 -c 'import json; print(json.load(open("metadata.json"))["KPlugin"]["Version"])')"
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "Invalid release version: $version" >&2; exit 1; }
tag="v$version"

# Don't publish older commits when a more recent push is already on main.
main_sha="$(gh api "repos/$GITHUB_REPOSITORY/git/ref/heads/main" --jq '.object.sha')"
if [[ "$main_sha" != "$GITHUB_SHA" ]]; then
    echo "main has advanced; the newer workflow will publish."
    exit 0
fi

# Recognize both common tag formats. Never overwrite an existing release or
# silently continue if the release API cannot be reached.
releases="$(gh release list --repo "$GITHUB_REPOSITORY" --limit 1000 --json tagName,isDraft)"
release_state="$(python3 -c '
import json, sys
version = sys.argv[1]
matches = [r for r in json.load(sys.stdin) if r["tagName"] in (version, "v" + version)]
print("published" if any(not r["isDraft"] for r in matches) else "draft" if matches else "none")
' "$version" <<< "$releases")"
case "$release_state" in
    published) echo "Deadlines $version already has a release; skipping."; exit 0 ;;
    draft) echo "A draft already exists for $version. Review it before publishing." >&2; exit 1 ;;
esac

# A pre-existing tag must identify exactly the tested commit. Never attach
# binaries to an unrelated tag, or move an existing tag.
refs="$(git ls-remote --tags "https://github.com/$GITHUB_REPOSITORY.git" \
    "refs/tags/$tag" "refs/tags/$tag^{}" "refs/tags/$version" "refs/tags/$version^{}")"
for candidate in "$tag" "$version"; do
    target="$(awk -v ref="refs/tags/$candidate" '$2 == ref {sha=$1} $2 == ref "^{}" {peeled=$1} END {print peeled ? peeled : sha}' <<< "$refs")"
    if [[ -n "$target" ]]; then
        [[ "$target" == "$GITHUB_SHA" ]] || {
            echo "Existing tag $candidate points to a different commit; bump the version." >&2
            exit 1
        }
        tag="$candidate"
        break
    fi
done

stage="$(mktemp -d)"
trap 'rm -rf -- "$stage"' EXIT

# Download the verified Windows outputs from this exact workflow run.
gh run download "$GITHUB_RUN_ID" --repo "$GITHUB_REPOSITORY" \
    --name Deadlines-Windows-x64 --dir "$stage"

setup="Deadlines-$version-Windows-x64-Setup.exe"
portable="Deadlines-$version-Windows-x64-Portable.zip"
plasmoid="Deadlines-$version.plasmoid"
[[ -s "$stage/$setup" && -s "$stage/$portable" && -s "$stage/SHA256SUMS.txt" ]] || {
    echo "Expected Windows artifacts are missing." >&2; exit 1;
}
(
    cd "$stage"
    tr -d '\r' < SHA256SUMS.txt > windows-checksums.txt
    sha256sum --check --strict windows-checksums.txt
    rm windows-checksums.txt
)

# A plasmoid is a ZIP archive with the manifest and contents at its root.
git archive --format=zip --output="$stage/$plasmoid" "$GITHUB_SHA" metadata.json contents LICENSE
python3 -m zipfile -t "$stage/$plasmoid"
(
    cd "$stage"
    sha256sum "$plasmoid" "$setup" "$portable" > SHA256SUMS.txt
)

# Match the section for this version only. If a future version has no
# changelog yet, let GitHub generate its notes rather than reuse old notes.
notes_args=(--generate-notes)
if [[ -f CHANGELOG.md ]]; then
    awk -v heading="## v$version" '
        /^## / { if (active) exit; active = ($0 == heading); next }
        active { print }
    ' CHANGELOG.md > "$stage/notes.md"
    if grep -q '[^[:space:]]' "$stage/notes.md"; then
        notes_args=(--notes-file "$stage/notes.md")
    fi
fi

# GH CLI uploads the assets before publishing the release. A failed
# upload cannot silently overwrite a previously published asset.
gh release create "$tag" \
    "$stage/$plasmoid" "$stage/$setup" "$stage/$portable" "$stage/SHA256SUMS.txt" \
    --repo "$GITHUB_REPOSITORY" --target "$GITHUB_SHA" \
    --title "Deadlines v$version" "${notes_args[@]}"
