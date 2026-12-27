# Troubleshooting

## My app says the port is busy, but no listener appears

Check the address, port, and protocol the app actually tried to bind. An IPv4 loopback address, an IPv6 loopback address, and a wildcard address are not interchangeable. `get-off-my-port` reports TCP listeners on the host at the time of the lookup. It does not test whether the app can bind, inspect UDP, or look inside a VM.

If a container or VM is involved, compare the host listener with the published host port and the service inside the guest. Start with read-only checks. For example, on a macOS host where HTTP port 80 is in question:

```sh
lsof -nP -a -iTCP:80 -sTCP:LISTEN
curl -v --max-time 3 http://127.0.0.1:80/
```

An HTTP response, even a `404`, shows that something answered on that address at that time. It does not identify the owning process or prove that the intended app answered. Use Docker's published-port listing or your VM manager's forwarding configuration to identify the mapping. If a service manager or VM owns the listener, change the mapping or stop it through that tool rather than killing the forwarding process by default.

### Case: DDEV on macOS with Lima

DDEV reported port 80 busy and selected another port. The script and a separate host `lsof` check initially showed no port 80 listener. Later checks showed Docker publishing the DDEV router on host loopback, HTTP answering there, and `limactl` listed as an IPv6 TCP listener on port 80. The checks were at different times and do not establish why the initial results disagreed. This case is not evidence of an IPv6 bug or a reason to add VM-specific discovery to the script.

## Something is listening, but the command can't tell me what

Without root, macOS `lsof` silently leaves out other users' processes. The command also checks `netstat`, which can see that a port is taken but not by whom. Run the `sudo` command it prints to identify the owner. If your own process and another user's both listen on the port, only yours is listed at first; the other is reported if it remains after a stop.

In some shells the command warns that it could not check for other users' listeners. macOS can give `netstat` no output when it is started by a program that didn't come with the system, such as Bash from Nix. The port may well be free, so the exit status is still `0`, but only the `sudo` command can confirm it.

Some ports are held by `launchd` (PID 1) on behalf of a service. The command refuses to signal `launchd`. Disable the service with `launchctl` instead. Other system services may restart as soon as they are stopped, and need the same treatment.

## Why aren't all rows from `lsof -i :PORT` shown?

A port number can appear in a remote endpoint or on a socket that is not listening. In the same DDEV session, a broad port 443 query showed outbound UDP traffic from desktop apps alongside the real TCP listener. Those apps were not candidates for termination. Use both a TCP selector and the `LISTEN` state when comparing results.

## What does the stop command's exit status mean?

Exit status `0` does not mean a process was stopped: no matches and declining confirmation are also successful outcomes. Status `1` means an error, a listener that could not be identified, or an incomplete stop; the command may already have signaled one or more processes. Read the output before retrying. `SIGTERM` is a request, not proof of exit: a process can ignore it or take longer than the 10-second wait, and a manager can start a new listener.

## What should maintainers watch for?

- Stock macOS `lsof` returns status `1` with no output both for an unused port and for one held by another user. Keep both distinct from a lookup that produces a diagnostic.
- `netstat` can return status `0` with no output, not even its header, depending on which program launched it. This was observed on macOS 27.2.1 under Nix Bash and Homebrew Python, but not Apple's Bash, Zsh, or Python. Treat a missing header as unknown, never as an unused port. Bats can run in either state, so tests that depend on `netstat` stub it.
- The original interactive function passed newline-delimited PIDs as one argument in the user's shell. Parse records explicitly rather than depending on unquoted expansion and the caller's word-splitting rules.
- A pipe is not a terminal. Exercise interactive confirmation with the pseudo-terminal fixture in `test/socket-fixture.py`, not `echo y | …`. Keep destructive tests scoped to fixture-owned processes.
