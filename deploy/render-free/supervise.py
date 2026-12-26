"""Keep the local proxy and foreground gateway in one fail-closed lifecycle."""
import contextlib
import os
from pathlib import Path
import re
import signal
import subprocess
import tempfile
import time
from urllib.parse import urlsplit

ROOT = Path('/opt/hermes/deploy/render-free')


def run_pair(commands):
    children = []
    stopping = False

    def stop(_signal, _frame):
        nonlocal stopping
        stopping = True

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    try:
        for command in commands:
            if stopping:
                break
            children.append(subprocess.Popen(command, start_new_session=True))
        while not stopping:
            if any(child.poll() is not None for child in children):
                print('Render Free: gateway or proxy exited; stopping both.', flush=True)
                return 1
            time.sleep(0.1)
        return 0
    finally:
        for child in children:
            if child.poll() is None:
                with contextlib.suppress(ProcessLookupError):
                    os.killpg(child.pid, signal.SIGTERM)
        deadline = time.monotonic() + 8
        for child in children:
            try:
                child.wait(timeout=max(0.1, deadline - time.monotonic()))
            except subprocess.TimeoutExpired:
                with contextlib.suppress(ProcessLookupError):
                    os.killpg(child.pid, signal.SIGKILL)
                child.wait()


def main():
    url = urlsplit(os.environ.get('RENDER_EXTERNAL_URL', ''))
    if (url.scheme != 'https' or not url.hostname
            or not re.fullmatch(r'[a-z0-9-]+\.onrender\.com', url.hostname)
            or url.username or url.password or url.port not in (None, 443)
            or url.query or url.fragment or url.path not in ('', '/')):
        raise SystemExit('A valid Render HTTPS origin is required.')
    os.umask(0o077)
    config = Path(tempfile.gettempdir()) / 'hermes-render-free-nginx.conf'
    if config.is_symlink():
        raise SystemExit('Refusing a symlink for proxy configuration.')
    config.write_text((ROOT / 'nginx.conf.template').read_text(encoding='utf-8').replace(
        '__PUBLIC_HOST__', url.hostname), encoding='utf-8')
    subprocess.run(['nginx', '-t', '-c', str(config)], check=True, timeout=30)
    return run_pair([
        ['/opt/hermes/.venv/bin/hermes', 'gateway', 'run', '--no-supervise'],
        ['nginx', '-c', str(config), '-g', 'daemon off;'],
    ])


if __name__ == '__main__':
    raise SystemExit(main())
