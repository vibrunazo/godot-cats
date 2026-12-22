"""Build and upload Cats release AAB to Google Play Internal Testing.

Uses Godot headless export (`Android Play` preset) and the official Google Play
Android Publisher REST API v3 via a service account JSON key.

Examples:
    python tools/publish_play.py --build-only
    python tools/publish_play.py --bump --notes "Kangaroo mouse + burrowing mole"
    python tools/publish_play.py --skip-build --track internal --status draft
"""

from __future__ import annotations

import argparse
import os
import re
import sys
from pathlib import Path

from google.auth.transport.requests import AuthorizedSession
from google.oauth2 import service_account

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools" / "capture"))
from run_godot import run_godot  # noqa: E402

DEFAULT_PACKAGE = "com.vibrunazo.cats"
DEFAULT_PRESET = "Android Play"
DEFAULT_AAB = ROOT / "build" / "cats.aab"
DEFAULT_SA_JSON = Path(r"G:\My Drive\dev\keystores\play-publisher.json")
SCOPES = ["https://www.googleapis.com/auth/androidpublisher"]
API_BASE = "https://androidpublisher.googleapis.com"


def _find_preset_block(text: str, preset_name: str) -> tuple[int, int]:
    """Return (start, end) character indices for the preset's `.options` block."""
    match = re.search(
        rf"^\[preset\.(\d+)\]\s*\n(?:[^\[]*\n)*?name=\"{re.escape(preset_name)}\"",
        text,
        flags=re.MULTILINE,
    )
    if not match:
        raise RuntimeError(f"Export preset '{preset_name}' not found in export_presets.cfg")
    idx = match.group(1)
    opt_header = f"[preset.{idx}.options]"
    opt_start = text.index(opt_header, match.end())
    next_section = re.search(r"^\[preset\.", text[opt_start + len(opt_header) :], flags=re.MULTILINE)
    opt_end = opt_start + len(opt_header) + next_section.start() if next_section else len(text)
    return opt_start, opt_end


def get_and_bump_version(preset_name: str, bump: bool, version_name: str | None) -> tuple[int, str]:
    """Read (and optionally increment) version/code and version/name in export_presets.cfg."""
    cfg_path = ROOT / "export_presets.cfg"
    text = cfg_path.read_text(encoding="utf-8")
    opt_start, opt_end = _find_preset_block(text, preset_name)
    block = text[opt_start:opt_end]

    code_m = re.search(r"^version/code=(\d+)$", block, flags=re.MULTILINE)
    name_m = re.search(r'^version/name="(.*)"$', block, flags=re.MULTILINE)
    if not code_m:
        raise RuntimeError(f"version/code not found under preset '{preset_name}'")

    code = int(code_m.group(1))
    vname = name_m.group(1) if name_m else "0.1.0"
    changed = False

    if bump:
        code += 1
        block = re.sub(r"^version/code=\d+$", f"version/code={code}", block, count=1, flags=re.MULTILINE)
        changed = True
    if version_name is not None:
        vname = version_name
        block = re.sub(r'^version/name=".*"$', f'version/name="{vname}"', block, count=1, flags=re.MULTILINE)
        changed = True

    if changed:
        cfg_path.write_text(text[:opt_start] + block + text[opt_end:], encoding="utf-8")
        print(f"Updated '{preset_name}' version -> code={code}, name={vname}")
    else:
        print(f"Using '{preset_name}' version -> code={code}, name={vname}")
    return code, vname


def build_aab(preset_name: str, aab_path: Path, timeout: float) -> None:
    """Export signed release AAB via headless Godot."""
    aab_path.parent.mkdir(parents=True, exist_ok=True)
    prev_mtime: float = aab_path.stat().st_mtime if aab_path.is_file() else 0.0
    rel_out = os.path.relpath(aab_path, ROOT).replace("\\", "/")
    print(f"Exporting release AAB via Godot preset '{preset_name}' -> {rel_out} ...")
    res = run_godot(
        ["--headless", "--path", ".", "--export-release", preset_name, rel_out],
        timeout=timeout,
        cwd=str(ROOT),
    )
    if res.timed_out:
        raise RuntimeError(f"Godot export timed out after {timeout}s")
    export_finished = (
        "[ DONE ] export" in (res.stdout or "")
        and aab_path.is_file()
        and aab_path.stat().st_mtime > prev_mtime
    )
    # Godot 4.7.2 on Windows occasionally exits with 0xC0000005 (3221225477) on teardown
    # after finishing the export cleanly.
    if res.returncode == 3221225477 and export_finished:
        print("Note: Godot exited with Windows teardown rc=3221225477 after '[ DONE ] export'.")
    elif res.returncode != 0 or not aab_path.is_file():
        tail_out = res.stdout[-2000:] if res.stdout else ""
        tail_err = res.stderr[-2000:] if res.stderr else ""
        raise RuntimeError(f"Godot export failed (rc={res.returncode}):\n{tail_out}\n{tail_err}")
    print(f"Built signed AAB: {aab_path} ({aab_path.stat().st_size:,} bytes)")


def upload_aab(
    package_id: str,
    aab_path: Path,
    sa_path: Path,
    track: str,
    status: str,
    release_name: str,
    notes: str,
) -> None:
    """Upload AAB to Google Play track via Android Publisher API v3."""
    if not sa_path.is_file():
        raise FileNotFoundError(
            f"Service account JSON not found at {sa_path}. "
            "Pass --service-account or set PLAY_SERVICE_ACCOUNT."
        )
    if not aab_path.is_file():
        raise FileNotFoundError(f"AAB not found at {aab_path}")

    creds = service_account.Credentials.from_service_account_file(str(sa_path), scopes=SCOPES)
    authed = AuthorizedSession(creds)

    edit_resp = authed.post(f"{API_BASE}/androidpublisher/v3/applications/{package_id}/edits", json={})
    if not edit_resp.ok:
        raise RuntimeError(f"edits.insert failed ({edit_resp.status_code}): {edit_resp.text}")
    edit_id: str = edit_resp.json()["id"]
    print(f"Opened Play edit {edit_id} for {package_id}")

    aab_bytes = aab_path.read_bytes()
    upload_url = (
        f"{API_BASE}/upload/androidpublisher/v3/applications/{package_id}"
        f"/edits/{edit_id}/bundles?uploadType=media"
    )
    up_resp = authed.post(
        upload_url,
        data=aab_bytes,
        headers={"Content-Type": "application/octet-stream"},
        timeout=300,
    )
    if not up_resp.ok:
        raise RuntimeError(f"bundles.upload failed ({up_resp.status_code}): {up_resp.text}")
    version_code = up_resp.json()["versionCode"]
    print(f"Uploaded bundle versionCode={version_code}")

    def _put_track(release_status: str):
        actual_name = f"{release_name} ({version_code})" if release_name else str(version_code)
        body = {
            "track": track,
            "releases": [
                {
                    "name": actual_name,
                    "versionCodes": [str(version_code)],
                    "status": release_status,
                    "releaseNotes": [{"language": "en-US", "text": notes}],
                }
            ],
        }
        return authed.put(
            f"{API_BASE}/androidpublisher/v3/applications/{package_id}/edits/{edit_id}/tracks/{track}",
            json=body,
        )

    track_resp = _put_track(status)
    if not track_resp.ok and status == "completed" and "draft" in track_resp.text.lower():
        print("App is still in draft state on Play Console; retrying release with status='draft'...")
        track_resp = _put_track("draft")
    if not track_resp.ok:
        raise RuntimeError(f"tracks.update failed ({track_resp.status_code}): {track_resp.text}")

    commit_resp = authed.post(
        f"{API_BASE}/androidpublisher/v3/applications/{package_id}/edits/{edit_id}:commit"
    )
    if not commit_resp.ok:
        raise RuntimeError(f"edits.commit failed ({commit_resp.status_code}): {commit_resp.text}")
    print(f"Committed edit {edit_id} -> track '{track}' (versionCode={version_code})!")


def main() -> int:
    parser = argparse.ArgumentParser(description="Build and publish Cats AAB to Google Play.")
    parser.add_argument("--package-id", default=DEFAULT_PACKAGE)
    parser.add_argument("--preset", default=DEFAULT_PRESET)
    parser.add_argument("--aab", default=str(DEFAULT_AAB))
    parser.add_argument(
        "--service-account",
        default=os.environ.get("PLAY_SERVICE_ACCOUNT", str(DEFAULT_SA_JSON)),
    )
    parser.add_argument("--track", default="internal")
    parser.add_argument("--status", default="completed", choices=["completed", "draft"])
    parser.add_argument("--bump", action="store_true", help="Increment version/code before building")
    parser.add_argument("--version-name", default=None, help="Optional new version/name")
    parser.add_argument("--notes", default="Internal test update")
    parser.add_argument("--build-only", action="store_true")
    parser.add_argument("--skip-build", action="store_true")
    parser.add_argument("--timeout", type=float, default=300.0)
    args = parser.parse_args()

    code, vname = get_and_bump_version(args.preset, args.bump, args.version_name)
    aab_path = Path(args.aab)
    if not args.skip_build:
        build_aab(args.preset, aab_path, args.timeout)
    if not args.build_only:
        upload_aab(
            package_id=args.package_id,
            aab_path=aab_path,
            sa_path=Path(args.service_account),
            track=args.track,
            status=args.status,
            release_name=vname,
            notes=args.notes,
        )
    return 0


if __name__ == "__main__":
    sys.exit(main())
