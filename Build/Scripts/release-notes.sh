#!/usr/bin/env bash
#
# Print GitHub release notes (Markdown) for a tag, grouped by conventional-commit type.
#
#   Build/Scripts/release-notes.sh <tag> [<previous-tag>]
#
# The previous tag defaults to the nearest `v*` tag before <tag>. Commits are listed oldest first.
# ci/test/chore/build/style/refactor commits are internal and left out; subjects that don't follow
# the `type(scope): subject` convention are listed under "Other". Breaking changes (`type!:`) are
# flagged.
set -euo pipefail

tag="${1:?usage: release-notes.sh <tag> [<previous-tag>]}"
if [ $# -ge 2 ]; then
    prev="$2"
else
    prev="$(git describe --tags --abbrev=0 --match 'v*' "${tag}^" 2>/dev/null || true)"
fi
repository="${GITHUB_REPOSITORY:-schliesser/imaginator}"

features="" fixes="" performance="" documentation="" other=""
pattern='^([a-z]+)(\(([^)]*)\))?(!)?: (.+)$'

while IFS=$'\t' read -r hash subject; do
    if [[ "$subject" =~ $pattern ]]; then
        type="${BASH_REMATCH[1]}"
        scope="${BASH_REMATCH[3]}"
        breaking="${BASH_REMATCH[4]}"
        text="${BASH_REMATCH[5]}"
    else
        type="other" scope="" breaking="" text="$subject"
    fi
    # GitHub renders raw HTML in Markdown; keep subjects like "render title on <img>" literal.
    text="${text//</&lt;}"
    text="${text//>/&gt;}"
    line="- ${breaking:+**BREAKING** }${scope:+${scope}: }${text} (${hash})"$'\n'
    case "$type" in
        feat) features+="$line" ;;
        fix) fixes+="$line" ;;
        perf) performance+="$line" ;;
        docs) documentation+="$line" ;;
        ci | test | chore | build | style | refactor) ;;
        *) other+="$line" ;;
    esac
done < <(git log --no-merges --reverse --format='%h%x09%s' "${prev:+${prev}..}${tag}")

section() {
    if [ -n "$2" ]; then
        printf '### %s\n\n%s\n' "$1" "$2"
    fi
}

section "Features" "$features"
section "Fixes" "$fixes"
section "Performance" "$performance"
section "Documentation" "$documentation"
section "Other" "$other"
if [ -z "${features}${fixes}${performance}${documentation}${other}" ]; then
    printf 'Maintenance release: internal changes only (CI, tests, tooling).\n\n'
fi
if [ -n "$prev" ]; then
    echo "**Full Changelog**: https://github.com/${repository}/compare/${prev}...${tag}"
fi
