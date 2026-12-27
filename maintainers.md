# Maintainers

## Work from a checkout

```sh
git clone https://github.com/TravisCarden/get-off-my-port.git
cd get-off-my-port
```

To run your working copy from anywhere, link it into a directory on your `PATH`. From the repository root:

```sh
sudo mkdir -p /usr/local/bin
sudo ln -s "$PWD/get-off-my-port" /usr/local/bin/get-off-my-port
get-off-my-port --version
```

If the destination already exists, check what it points to before replacing it. A symlink picks up branch switches and uncommitted edits immediately. The README's `curl` command writes through the symlink and would overwrite your working copy, so remove the symlink (`sudo rm /usr/local/bin/get-off-my-port`) before using it. For unattended jobs that should not change with the checkout, use a copy from a specific release instead.

## Test

From the repository root, install Python 3 and run:

```sh
git submodule update --init test/bats
./test/run-test.sh
```

The runner prefers the pinned Bats checkout and also accepts an installed `bats`. Pass Bats options through the runner, for example `./test/run-test.sh --filter IPv6`.

## Release

Once the changes are on `main`, create an annotated tag named `vMAJOR.MINOR.PATCH` that matches `get-off-my-port --version`. Put the user-facing release notes in the tag annotation. Push the tag to trigger the macOS tests and release checks. If they pass, GitHub Actions publishes the tagged script as the `get-off-my-port` release asset. The README's quick install follows the latest published release. Update the version and use a new tag for a new release rather than moving an existing tag.
