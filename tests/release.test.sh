#!/usr/bin/env bash
# Exercise the release script without contacting GitHub or publishing anything.
set -euo pipefail
cd "$(dirname "$0")/.."
scratch="$(mktemp -d)"
trap 'rm -rf -- "$scratch"' EXIT
export GITHUB_REPOSITORY=test/deadlines GITHUB_REF=refs/heads/main GITHUB_RUN_ID=123
# Assign before exporting: export VAR="$(command)" masks command failures.
# Always use the actual checked-out commit, even outside GitHub Actions.
if ! test_sha="$(git rev-parse --verify HEAD)"; then
    echo "Cannot resolve the checked-out commit for the release test." >&2
    exit 1
fi
if [[ ! "$test_sha" =~ ^[0-9a-f]{40}$ ]]; then
    echo "Invalid checked-out commit SHA: $test_sha" >&2
    exit 1
fi
export GITHUB_SHA="$test_sha"
export TEST_VERSION="$(python3 -c 'import json; print(json.load(open("metadata.json"))["KPlugin"]["Version"])')"
export RELEASE_TEST_LOG="$scratch/published"
export REAL_GIT="$(command -v git)"
mkdir "$scratch/bin"
cat > "$scratch/bin/gh" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case "$1/$2" in
    api/*)
        if [[ "$MOCK_MODE" == stale ]]; then echo 0000000000000000000000000000000000000000
        else echo "$GITHUB_SHA"; fi ;;
    release/list)
        case "$MOCK_MODE" in
            existing) printf '[{"tagName":"%s","isDraft":false}]\n' "$TEST_VERSION" ;;
            draft) printf '[{"tagName":"v%s","isDraft":true}]\n' "$TEST_VERSION" ;;
            *) echo '[]' ;;
        esac ;;
    run/download)
        stage="${@: -1}"
        setup="Deadlines-$TEST_VERSION-Windows-x64-Setup.exe"
        portable="Deadlines-$TEST_VERSION-Windows-x64-Portable.zip"
        echo test-installer > "$stage/$setup"
        echo test-portable > "$stage/$portable"
        (cd "$stage"; sha256sum "$setup" "$portable" > SHA256SUMS.txt)
        if [[ "$MOCK_MODE" == bad-checksum ]]; then echo broken >> "$stage/$setup"; fi ;;
    release/create)
        [[ "$3" == "v$TEST_VERSION" ]]
        [[ "$(basename "$4")" == "Deadlines-$TEST_VERSION.plasmoid" ]]
        [[ "$(basename "$5")" == "Deadlines-$TEST_VERSION-Windows-x64-Setup.exe" ]]
        [[ "$(basename "$6")" == "Deadlines-$TEST_VERSION-Windows-x64-Portable.zip" ]]
        [[ "$(basename "$7")" == SHA256SUMS.txt ]]
        (cd "$(dirname "$4")"; sha256sum --check SHA256SUMS.txt)
        python3 -c 'import sys, zipfile; z=zipfile.ZipFile(sys.argv[1]); assert "metadata.json" in z.namelist() and "contents/ui/main.qml" in z.namelist() and "LICENSE" in z.namelist()' "$4"
        printf '%s\n' "$@" > "$RELEASE_TEST_LOG" ;;
    *) echo "Unexpected gh command" >&2; exit 1 ;;
esac
MOCK
cat > "$scratch/bin/git" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$1" == ls-remote ]]; then
    case "$MOCK_MODE" in
        mismatched-tag) printf '0000000000000000000000000000000000000000\trefs/tags/v%s\n' "$TEST_VERSION" ;;
        matching-tag) printf '%s\trefs/tags/v%s\n' "$GITHUB_SHA" "$TEST_VERSION" ;;
    esac
    exit 0
fi
exec "$REAL_GIT" "$@"
MOCK
chmod +x "$scratch/bin/"*
export PATH="$scratch/bin:$PATH"

for mode in existing stale draft mismatched-tag bad-checksum matching-tag fresh; do
    rm -f "$RELEASE_TEST_LOG"
    export MOCK_MODE="$mode"
    case "$mode" in
        draft|mismatched-tag|bad-checksum)
            if bash scripts/publish-release.sh; then echo "Unexpected success: $mode" >&2; exit 1; fi
            [[ ! -e "$RELEASE_TEST_LOG" ]] ;;
        existing|stale)
            bash scripts/publish-release.sh
            [[ ! -e "$RELEASE_TEST_LOG" ]] ;;
        matching-tag|fresh)
            bash scripts/publish-release.sh
            [[ -s "$RELEASE_TEST_LOG" ]]
            grep -Fxq -- "$GITHUB_SHA" "$RELEASE_TEST_LOG" ;;
    esac
    echo "PASS: release automation ($mode)"
done
