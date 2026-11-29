import os
import shutil
import signal
import socket
import subprocess
import sys
import time
from contextlib import suppress
from urllib.request import ProxyHandler, build_opener

from core.config import BASE_DIR, get_settings


def signal_group(pid, sig):
    try:
        os.killpg(pid, sig)
        return True
    except ProcessLookupError:
        return False


def cleanup(processes):
    if not processes:
        return

    print("\nStopping ShockTrack...", flush=True)
    groups = {process.pid for _, process in processes}

    for pid in groups:
        signal_group(pid, signal.SIGTERM)

    deadline = time.monotonic() + 8
    while groups and time.monotonic() < deadline:
        for _, process in processes:
            process.poll()

        groups = {pid for pid in groups if signal_group(pid, 0)}
        if groups:
            time.sleep(0.1)

    for pid in groups:
        signal_group(pid, signal.SIGKILL)

    for _, process in processes:
        with suppress(subprocess.TimeoutExpired):
            process.wait(timeout=1)


def main():
    processes = []
    stopping = 0

    def stop(signum, _frame):
        nonlocal stopping
        stopping = stopping or signum

    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, stop)

    def launch(name, command):
        process = subprocess.Popen(
            command,
            cwd=BASE_DIR,
            stdin=subprocess.DEVNULL,
            start_new_session=True,
        )
        processes.append((name, process))
        return process

    try:
        settings = get_settings()
        cloudflared = shutil.which("cloudflared")
        if not cloudflared:
            raise RuntimeError("cloudflared was not found on PATH.")

        host = {"0.0.0.0": "127.0.0.1", "::": "::1"}.get(
            settings.server_host, settings.server_host
        )
        address = f"[{host}]" if ":" in host else host
        url = f"http://{address}:{settings.server_port}"

        try:
            connection = socket.create_connection(
                (host, settings.server_port), timeout=0.5
            )
        except OSError:
            pass
        else:
            connection.close()
            raise RuntimeError(
                f"Port {settings.server_port} is already in use. "
                "Stop the previous run first."
            )

        command = [
            sys.executable, "-m", "uvicorn", "pyTrack:app",
            "--host", settings.server_host,
            "--port", str(settings.server_port),
            "--log-level", settings.log_level,
            "--timeout-graceful-shutdown", "5",
        ]
        if settings.reload:
            command.append("--reload")

        api = launch("API", command)
        opener = build_opener(ProxyHandler({}))
        deadline = time.monotonic() + 30

        while not stopping:
            if api.poll() is not None:
                raise RuntimeError(f"API exited with code {api.returncode}.")

            try:
                with opener.open(f"{url}/status", timeout=1) as response:
                    if response.status == 200:
                        break
            except OSError:
                pass

            if time.monotonic() >= deadline:
                raise RuntimeError(
                    "API did not become ready within 30 seconds.")

            time.sleep(0.2)

        if stopping:
            return 128 + stopping

        launch("Tunnel", [cloudflared, "tunnel", "--url", url])
        print(
            f"Local dashboard: {url}\nPress Ctrl+C to stop everything.",
            flush=True,
        )

        while not stopping:
            for name, process in processes:
                if process.poll() is not None:
                    raise RuntimeError(
                        f"{name} exited with code {process.returncode}."
                    )
            time.sleep(0.2)

        return 128 + stopping

    except (OSError, RuntimeError, ValueError) as error:
        print(f"ShockTrack: {error}", file=sys.stderr)
        return 1
    finally:
        cleanup(processes)


if __name__ == "__main__":
    sys.exit(main())
