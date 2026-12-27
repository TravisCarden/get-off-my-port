#!/bin/sh

cd "$(dirname "$0")" || exit 1

for tool in lsof ps python3; do
    if ! command -v "$tool" >/dev/null; then
        printf 'Error: %s is required to run the tests.\n' "$tool" >&2
        exit 1
    fi
done

if [ -x bats/bin/bats ]; then
    exec bats/bin/bats "$@" test.bats
fi
if command -v bats >/dev/null; then
    exec bats "$@" test.bats
fi
printf '%s\n' 'Error: Bats not found. From the repository root, run: git submodule update --init test/bats' >&2
exit 1
