import os
import pty
import select
import signal
import socket
import subprocess
import sys
import time


def confirm(answer, command):
    master, slave = pty.openpty()
    output = bytearray()
    try:
        with subprocess.Popen(command, stdin=slave, stdout=slave, stderr=slave) as child:
            os.close(slave)
            slave = None
            try:
                deadline = time.monotonic() + 5
                answered = False
                while time.monotonic() < deadline:
                    if not select.select([master], [], [], max(0, deadline - time.monotonic()))[0]:
                        break
                    try:
                        chunk = os.read(master, 4096)
                    except OSError as exc:
                        # Linux PTYs report EIO at EOF after the slave closes.
                        import errno

                        if exc.errno != errno.EIO:
                            raise
                        break
                    if not chunk:
                        break
                    output.extend(chunk)
                    if not answered and b"[y/N] " in output:
                        os.write(master, answer.encode() + b"\n")
                        answered = True
                return child.wait(timeout=max(0, deadline - time.monotonic()))
            finally:
                if child.poll() is None:
                    child.kill()
                sys.stdout.buffer.write(output)
    finally:
        os.close(master)
        if slave is not None:
            os.close(slave)


mode, *args = sys.argv[1:]
if mode == "confirm":
    sys.exit(confirm(args[0], args[1:]))

# Tests use the process group to limit lookups and cleanup to this fixture.
os.setpgrp()

with socket.socket(socket.AF_INET6 if mode == "ipv6" else socket.AF_INET) as connection:
    if mode == "client":
        connection.connect(("127.0.0.1", int(args[0])))
    else:
        connection.bind(("::1" if mode == "ipv6" else "127.0.0.1", 0))
        connection.listen()
    if mode == "ignore-term":
        signal.signal(signal.SIGTERM, signal.SIG_IGN)
    elif mode == "slow-term":

        def stop_slowly(*_):
            time.sleep(3)
            sys.exit()

        signal.signal(signal.SIGTERM, stop_slowly)
    elif mode == "workers":
        workers = []
        for _ in range(2):
            worker = os.fork()
            if not worker:
                while True:
                    signal.pause()
            workers.append(worker)

        def stop_workers(*_):
            for worker in workers:
                os.kill(worker, signal.SIGKILL)
            for worker in workers:
                os.waitpid(worker, 0)
            sys.exit()

        signal.signal(signal.SIGTERM, stop_workers)
    print(connection.getsockname()[1], flush=True)
    while True:
        signal.pause()
