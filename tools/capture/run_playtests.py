"""Run the gameplay playtest harnesses and print one summary line each.

Run from the repository root:
    python tools/capture/run_playtests.py             # every playtest_*.gd
    python tools/capture/run_playtests.py ninja mother # only the named ones
Playtests are independent processes, so a few run at once (WORKERS keeps that modest because
each one renders a window). Failed checks and script errors are listed under their playtest.
A playtest that reports PASS and then crashes while quitting is called out separately.
"""

from __future__ import annotations

import glob
import os
import re
import subprocess
import sys
import threading
import time
from concurrent.futures import ThreadPoolExecutor

from run_godot import resolve_godot

CAPTURE_DIR: str = "tools/capture"
SCREENSHOT_DIR: str = "captures/new"
TIME_LIMIT: float = 60.0
GRACE_AFTER_ERROR: float = 5.0
WORKERS: int = max(1, min(4, (os.cpu_count() or 4) // 3))
PROBLEM: re.Pattern[str] = re.compile(r"\bFAIL|SCRIPT ERROR|Parse Error|^ERROR:|TIMEOUT", re.IGNORECASE)


def run_until_done(args: list[str]) -> tuple[str, int, bool]:
    """Run Godot and return its output, exit code and whether it had to be stopped.

    A script error usually leaves a playtest waiting for its own time limit, so it only gets a
    few more seconds to finish after one.
    """
    proc: subprocess.Popen[str] = subprocess.Popen(
        [resolve_godot()] + args,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    stopped: threading.Event = threading.Event()

    def stop() -> None:
        stopped.set()
        proc.kill()

    timers: list[threading.Timer] = [threading.Timer(TIME_LIMIT, stop)]
    timers[0].start()
    lines: list[str] = []
    assert proc.stdout is not None
    for line in proc.stdout:
        lines.append(line)
        if "SCRIPT ERROR" in line and len(timers) == 1:
            timers.append(threading.Timer(GRACE_AFTER_ERROR, stop))
            timers[1].start()
    code: int = proc.wait()
    for timer in timers:
        timer.cancel()
    return "".join(lines), code, stopped.is_set()


def run_one(name: str) -> tuple[bool, str]:
    """Run one playtest and return whether its checks passed plus a printable report."""
    started: float = time.monotonic()
    text, code, stopped = run_until_done(["--path", ".", "-s", f"res://{CAPTURE_DIR}/playtest_{name}.gd"])
    lines: list[str] = text.splitlines()
    checks: int = sum(1 for line in lines if " ok: " in line or line.rstrip().endswith(" ok"))
    problems: list[str] = [line.strip()[:200] for line in lines if PROBLEM.search(line)]
    reported_pass: bool = any(re.match(r"PLAYTEST.*\bPASS\s*$", line) for line in lines)
    # A script error ends the function it happens in, so the checks after it never ran.
    ok: bool = reported_pass and not stopped and "SCRIPT ERROR" not in text
    note: str = "" if code == 0 else f", exit code {code}"
    if ok and code != 0:
        note += " (checks passed, then crashed while quitting)"
    took: float = time.monotonic() - started
    report: list[str] = [f"{'PASS' if ok else 'FAIL'} {name}: {checks} ok in {took:.0f}s{note}"]
    report += [f"    {line}" for line in problems[:12]]
    return ok, "\n".join(report)


def main() -> int:
    # Playtests save screenshots here. The folder is ignored by git, so a fresh clone does not have it.
    os.makedirs(SCREENSHOT_DIR, exist_ok=True)
    with open(os.path.join(os.path.dirname(SCREENSHOT_DIR), ".gdignore"), "a", encoding="utf-8"):
        pass
    names: list[str] = sys.argv[1:]
    if not names:
        paths: list[str] = sorted(glob.glob(f"{CAPTURE_DIR}/playtest_*.gd"))
        names = [os.path.basename(p)[len("playtest_"):-len(".gd")] for p in paths]
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        results: list[tuple[bool, str]] = list(pool.map(run_one, names))
    for _ok, report in results:
        print(report)
    return 0 if all(ok for ok, _report in results) else 1


if __name__ == "__main__":
    sys.exit(main())
