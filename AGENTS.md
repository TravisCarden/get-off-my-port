# Get off my port!

Keep the CLI a single script compatible with macOS's stock `/bin/bash` (Bash 3.2) and system tools. When CLI behavior changes, update its help, README examples, and the affected Bats tests together.

The README opening is the owner's voice: leave it as written. Killing the process that stole your port is the project's purpose, even though listing is the default, so keep high-level messaging about that and put technical precision in the details.

## Process safety

For discovery or termination changes, inspect `lookup`, `check_other_users`, and `process_port` in `get-off-my-port` and the fixtures in `test/`. A port number in `lsof` output does not establish that a process listens on that local port, and an empty result does not establish that nobody does. Preserve inspection by default, and require explicit consent for termination. Recheck that the displayed targets still own the listener before sending `SIGTERM`, and never signal PID 1. Do not escalate automatically, to `SIGKILL` or to `sudo`.

For reports that a port is busy but no listener appears, or when changing socket discovery or interactive confirmation, read [Troubleshooting](TROUBLESHOOTING.md) for the DDEV/Lima case and macOS gotchas.

## Testing

Use `./test/run-test.sh` from the repository root; see [maintainers.md](maintainers.md#test) for setup and filtering. The fixtures use OS-assigned loopback ports and start only in tests that need sockets. Stop tests constrain the real lookup to the fixture's process group. Preserve that boundary when adding termination tests, and assert the effect on the fixture rather than just the printed message.
