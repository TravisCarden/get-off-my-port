#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/../.."

tag=${1:-}
ref="refs/tags/$tag"
component='(0|[1-9][0-9]*)'
if [[ ! $tag =~ ^v$component\.$component\.$component$ ]]; then
    printf 'Expected a release tag named vMAJOR.MINOR.PATCH: %s\n' "$tag" >&2
    exit 1
fi
if [[ $(git cat-file -t "$ref" 2>/dev/null) != tag ]]; then
    printf 'Release tag must be annotated: %s\n' "$tag" >&2
    exit 1
fi
if [[ $(git rev-parse HEAD) != "$(git rev-parse "$ref^{commit}")" ]]; then
    printf 'The checkout does not match release tag %s.\n' "$tag" >&2
    exit 1
fi
if ! git merge-base --is-ancestor HEAD refs/remotes/origin/main; then
    printf 'Release tag %s must point to a commit on origin/main.\n' "$tag" >&2
    exit 1
fi

version_output=$(./get-off-my-port --version)
if [[ $version_output != "get-off-my-port ${tag#v} "* ]]; then
    printf 'Release tag %s does not match: %s\n' "$tag" "$version_output" >&2
    exit 1
fi
