![The angry old 'Get off my port!' man doesn't appreciate squatters.](resources/mascot-384x384.png)

# Get off my port! - find and kill processes that steal your network ports

It happens just often enough to regularly waste your time without leading to a durable solution: some uppity young process takes the port you obviously want and laughs in your face. You keep finding yourself Googling "what's using port 80?" and "how to permanently disable Mac's built-in Apache server" (as a not-so-random example), but it never sticks. `get-off-my-port` finds out what's using the port and kills it so you can get back to work.

Note: it's not a permanent solution. It's a quick hack to get you unblocked in a pinch, and you'll probably have to do it again the next time you reboot. Also, it's a power tool--be careful where you point it.

## Install

Install or update to the [latest release](https://github.com/TravisCarden/get-off-my-port/releases/latest):

```sh
sudo curl -fsSL --create-dirs -o /usr/local/bin/get-off-my-port https://github.com/TravisCarden/get-off-my-port/releases/latest/download/get-off-my-port && sudo chmod +x /usr/local/bin/get-off-my-port
```

**Prefer to read it first?** Download the same file, read it, and then install it:

```sh
curl -fsSLO https://github.com/TravisCarden/get-off-my-port/releases/latest/download/get-off-my-port
less get-off-my-port
sudo mkdir -p /usr/local/bin && sudo install -m 755 get-off-my-port /usr/local/bin/get-off-my-port
```

`/usr/local/bin` is root-owned, so these commands use `sudo`; it's also on macOS's default `PATH`, so the command works as soon as it's installed. To uninstall, run `sudo rm /usr/local/bin/get-off-my-port`. The script uses only tools that come with macOS.

You might also like to rename it to something shorter, like `gomp`, if that name's not taken on your machine. (See how thoughtful I was about that, [GNU Offloading and Multi-Processing Project](https://gcc.gnu.org/projects/gomp/) and [Git cOMPare](https://github.com/MarkForged/GOMP)?)

```sh
sudo mv /usr/local/bin/get-off-my-port /usr/local/bin/gomp
```

## Use

```sh
get-off-my-port 80                 # Inspect by default; --info is also available.
get-off-my-port --kill 80          # Review the targets and confirm in a terminal.
get-off-my-port --kill --force 80  # Skip confirmation for unattended use.
```

`--force` does not send `SIGKILL`. Both stop modes send only `SIGTERM` and wait up to 10 seconds for the port to clear. This is not a UDP or container-network inspector.

macOS won't let you identify or stop another user's processes, including system services like the built-in Apache, without `sudo`. If one of those has your port, or the command can't rule it out, it says so and prints the `sudo` command to run.

If you often check the same port, set `GET_OFF_MY_PORT_DEFAULT_PORT`. An explicit port takes precedence.

Existing users: a bare port now inspects instead of prompting to stop. Use `--kill` to restore the prompt, and `--kill --force` in scripts that previously used `--force` alone.

Exit status `0` includes finding no listeners or declining confirmation; it does not mean a process was stopped. Exit status `1` can occur after one or more signals have been sent. If your app still reports a busy port, see [Troubleshooting](TROUBLESHOOTING.md) for host and VM checks.

For development, testing, and releases, see [maintainers.md](maintainers.md).
