#!/usr/bin/env bats

setup() {
    unset GET_OFF_MY_PORT_DEFAULT_PORT
    cli="$BATS_TEST_DIRNAME/../get-off-my-port"
    fixture="$BATS_TEST_DIRNAME/socket-fixture.py"
    children=()
}

teardown() {
    local pid running
    running=$(jobs -pr)
    for pid in "${children[@]}"; do
        if [[ $'\n'$running$'\n' == *$'\n'"$pid"$'\n'* ]]; then
            # Fixtures lead their own process group once they are ready.
            kill -KILL -- "-$pid" 2>/dev/null || kill -KILL "$pid"
        fi
        wait "$pid" 2>/dev/null || true
    done
}

start_socket() {
    local attempt
    local ready="$BATS_TEST_TMPDIR/socket-$1"
    : >"$ready"
    python3 "$fixture" "$@" >"$ready" 3>&- &
    socket_pid=$!
    children+=("$socket_pid")
    for ((attempt = 0; attempt < 100; attempt++)); do
        if IFS= read -r socket_port <"$ready" && [[ $socket_port =~ ^[0-9]+$ ]]; then
            return 0
        fi
        kill -0 "$socket_pid" 2>/dev/null || break
        sleep 0.02
    done
    printf 'Socket fixture %s did not become ready.\n' "$1" >&2
    return 1
}

start_stop_fixture() {
    start_socket "${1:-ipv4}"
    export FIXTURE_PID=$socket_pid REAL_LSOF
    REAL_LSOF=$(command -v lsof)
    # Keep the real lookup but make unrelated host processes invisible in stop tests.
    stub lsof 'exec "$REAL_LSOF" "$@" -a -g "$FIXTURE_PID"'
}

stub() {
    printf '#!/bin/sh\n%s\n' "$2" >"$BATS_TEST_TMPDIR/$1"
    chmod +x "$BATS_TEST_TMPDIR/$1"
    export PATH="$BATS_TEST_TMPDIR:$PATH"
}

# macOS decides whether netstat works based on what launched it, so tests that
# depend on its answer supply one. Arguments are listening addresses.
stub_netstat() {
    local address body='echo "Proto Recv-Q Send-Q  Local Address  Foreign Address  (state)"'
    for address in "$@"; do
        body+=$'\n'"echo 'tcp4 0 0 $address *.* LISTEN'"
    done
    stub netstat "$body"
}

# Bats ignores a failing "! command" unless it ends the test.
assert_stopped() {
    if kill -0 "$1" 2>/dev/null; then
        printf 'PID %s is still running.\n' "$1" >&2
        return 1
    fi
}

@test "help and version are available without runtime tools" {
    run env PATH=/usr/bin:/bin "$cli" --help
    [ "$status" -eq 0 ]
    [[ $output == *'Usage: get-off-my-port'* ]]
    run env PATH=/usr/bin:/bin "$cli" --version
    [ "$status" -eq 0 ]
    [[ $output =~ ^get-off-my-port\ [0-9]+\.[0-9]+\.[0-9]+\ https://github\.com/TravisCarden/get-off-my-port$ ]]
}

@test "missing port and unknown option report usage errors" {
    run "$cli"
    [ "$status" -eq 1 ]
    [[ $output == *'No port specified'* ]]
    run "$cli" --unknown
    [ "$status" -eq 1 ]
    [[ $output == *'Unknown option: --unknown'* ]]
}

@test "invalid, empty, out-of-range, and oversized ports are rejected" {
    local invalid
    for invalid in abc '' 0 65536 18446744073709551617; do
        run "$cli" -- "$invalid"
        [ "$status" -eq 1 ]
        [[ $output == *'Port must be a decimal number between 1 and 65535.'* ]]
    done
}

@test "force requires kill and inspection cannot be combined with kill" {
    run "$cli" --force 80
    [ "$status" -eq 1 ]
    [[ $output == *'--force requires --kill'* ]]
    run "$cli" --info --kill 80
    [ "$status" -eq 1 ]
    [[ $output == *'--info and --kill cannot be used together'* ]]
}

@test "inspection uses the default port and excludes an established client" {
    start_socket ipv4
    local server_pid=$socket_pid port=$socket_port
    start_socket client "$port"
    export GET_OFF_MY_PORT_DEFAULT_PORT="00$port"
    run "$cli"
    [ "$status" -eq 0 ]
    [[ $output == *"PID $server_pid "* ]]
    [[ $output != *"PID $socket_pid "* ]]
    kill -0 "$server_pid"
}

@test "inspection finds an IPv6 loopback listener" {
    start_socket ipv6
    run "$cli" --info "$socket_port"
    [ "$status" -eq 0 ]
    [[ $output == *"PID $socket_pid "*"[::1]:$socket_port"* ]]
}

@test "a diagnostic from lsof is an error, not an empty port" {
    stub lsof 'echo "lsof: test lookup failed" >&2; exit 1'
    run "$cli" --kill --force 80
    [ "$status" -eq 1 ]
    [[ $output == *'lsof: test lookup failed'* ]]
    [[ $output != *'No local TCP listeners'* ]]
}

@test "piped confirmation cannot authorize a signal" {
    start_stop_fixture
    run bash -c 'printf "y\n" | "$@"' _ "$cli" --kill "$socket_port"
    [ "$status" -eq 1 ]
    [[ $output == *'Confirmation requires a terminal'* ]]
    kill -0 "$socket_pid"
}

@test "declining in a terminal leaves the listener alive" {
    start_stop_fixture
    run python3 "$fixture" confirm n "$cli" --kill "$socket_port"
    [ "$status" -eq 0 ]
    [[ $output == *'Canceled. No signals sent.'* ]]
    kill -0 "$socket_pid"
}

@test "confirming in a terminal stops the listener" {
    start_stop_fixture
    run python3 "$fixture" confirm y "$cli" --kill "$socket_port"
    [ "$status" -eq 0 ]
    assert_stopped "$socket_pid"
}

@test "unattended stop removes the listener and a second stop is a no-op" {
    start_stop_fixture
    run "$cli" --kill --force "$socket_port"
    [ "$status" -eq 0 ]
    assert_stopped "$socket_pid"
    run "$cli" --kill --force "$socket_port"
    [ "$status" -eq 0 ]
    [[ $output == *'No local TCP listeners found'* ]]
}

@test "a listener that ignores SIGTERM is reported as still listening" {
    start_stop_fixture ignore-term
    run "$cli" --kill --force "$socket_port"
    [ "$status" -eq 1 ]
    [[ $output == *'still listening'* ]]
    kill -0 "$socket_pid"
}

@test "a listener that shuts down slowly is given time to finish" {
    start_stop_fixture slow-term
    run "$cli" --kill --force "$socket_port"
    [ "$status" -eq 0 ]
    assert_stopped "$socket_pid"
}

@test "workers that exit with their parent are not a failure" {
    start_stop_fixture workers
    run "$cli" --info "$socket_port"
    [ "$(grep -c '^  PID ' <<<"$output")" -eq 3 ]
    run "$cli" --kill --force "$socket_port"
    [ "$status" -eq 0 ]
    [[ $output != *'Error:'* ]]
    assert_stopped "$socket_pid"
}

# Stock lsof hides other users' sockets exactly this way: status 1, no output.
@test "a listener that lsof cannot see is reported, not called unused" {
    stub lsof 'exit 1'
    stub_netstat '*.8080' '127.0.0.1.80'
    local mode
    for mode in --info '--kill --force'; do
        # shellcheck disable=SC2086
        run "$cli" $mode 80
        [ "$status" -eq 1 ]
        [[ $output == *'To identify it, run: sudo '*'get-off-my-port 80'* ]]
        [[ $output != *'No local TCP listeners'* ]]
    done
}

@test "another port with the same ending is not mistaken for a listener" {
    stub lsof 'exit 1'
    stub_netstat '*.8080'
    run "$cli" 80
    [ "$status" -eq 0 ]
    [ "$output" = 'No local TCP listeners found on port 80.' ]
}

@test "silence from netstat is a warning, not proof of an unused port" {
    stub lsof 'exit 1'
    stub netstat 'exit 0'
    run "$cli" 80
    [ "$status" -eq 0 ]
    [[ $output == *'Could not check for listeners owned by other users.'* ]]
    [[ $output == *'run: sudo '*'get-off-my-port 80'* ]]
}

@test "another user's listener that outlives a stop is reported" {
    start_stop_fixture
    stub_netstat "*.$socket_port"
    run "$cli" --kill --force "$socket_port"
    [ "$status" -eq 1 ]
    [[ $output == *'probably belongs to another user'* ]]
    assert_stopped "$socket_pid"
}

@test "launchd is never signaled" {
    # shellcheck disable=SC2016
    stub lsof 'printf "%s\n" p1 claunchd f3 "n*:80"'
    run "$cli" --kill --force 80
    [ "$status" -eq 1 ]
    [[ $output == *'launchd (PID 1) holds port 80'* ]]
    [[ $output != *'Sent SIGTERM'* ]]
}
