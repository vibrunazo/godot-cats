"""Set up Google Play AAB release export for Godot 4.7.

Generates a fresh PKCS12 upload keystore outside the repo (if absent),
extracts Godot's Android Gradle build template to `android/build`, and
adds an `Android Play` release AAB preset (`preset.1`) to
`export_presets.cfg` and `.godot/export_credentials.cfg`.
"""

from __future__ import annotations

import argparse
import os
import secrets
import string
import subprocess
import sys
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_KEYSTORE_DIR = Path(r"G:\My Drive\dev\keystores")
DEFAULT_KEYTOOL = Path(r"C:\Program Files\Android\Android Studio UE\jbr\bin\keytool.exe")
DEFAULT_TEMPLATE_ZIP = (
    Path(os.environ.get("APPDATA", Path.home() / "AppData" / "Roaming"))
    / "Godot"
    / "export_templates"
    / "4.7.2.stable"
    / "android_source.zip"
)


def generate_keystore(ks_path: Path, alias: str, package_id: str, keytool: Path) -> str:
    """Create a PKCS12 RSA-2048 upload keystore and sibling backup info file."""
    info_path = ks_path.with_name(ks_path.stem + "-info.txt")
    if ks_path.exists():
        if info_path.exists():
            for line in info_path.read_text(encoding="utf-8").splitlines():
                if line.startswith("Password: "):
                    print(f"Reusing existing keystore: {ks_path}")
                    return line.split("Password: ", 1)[1].strip()
        raise RuntimeError(f"Keystore already exists without info file: {ks_path}")

    ks_path.parent.mkdir(parents=True, exist_ok=True)
    alphabet = string.ascii_letters + string.digits
    password = "".join(secrets.choice(alphabet) for _ in range(24))

    cmd = [
        str(keytool),
        "-genkeypair",
        "-v",
        "-keystore",
        str(ks_path),
        "-storetype",
        "PKCS12",
        "-keyalg",
        "RSA",
        "-keysize",
        "2048",
        "-validity",
        "10000",
        "-alias",
        alias,
        "-storepass",
        password,
        "-keypass",
        password,
        "-dname",
        "CN=vibrunazo, OU=Cats, O=vibrunazo, L=Unknown, ST=Unknown, C=BR",
    ]
    res = subprocess.run(cmd, shell=False, capture_output=True, text=True, timeout=30)
    if res.returncode != 0:
        raise RuntimeError(f"keytool failed ({res.returncode}):\n{res.stdout}\n{res.stderr}")

    info_path.write_text(
        f"Keystore: {ks_path}\nAlias: {alias}\nPassword: {password}\nPackage: {package_id}\n",
        encoding="utf-8",
    )
    print(f"Generated upload keystore: {ks_path}")
    print(f"Saved backup credentials note: {info_path}")
    return password


def extract_android_template(template_zip: Path) -> None:
    """Extract Godot's Android Gradle source template into `android/build`."""
    build_dir = ROOT / "android" / "build"
    if (build_dir / "build.gradle").exists():
        print(f"Android build template already present: {build_dir}")
        return
    if not template_zip.exists():
        raise FileNotFoundError(f"Godot Android source template not found: {template_zip}")

    build_dir.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(template_zip, "r") as zf:
        zf.extractall(build_dir)
    (ROOT / "android" / ".build_version").write_text("4.7.2.stable\n", encoding="utf-8")
    gdignore = build_dir / ".gdignore"
    if not gdignore.exists():
        gdignore.write_text("", encoding="utf-8")
    gradle_props = build_dir / "gradle.properties"
    if gradle_props.exists():
        props_text = gradle_props.read_text(encoding="utf-8")
        if "org.gradle.daemon=" not in props_text:
            gradle_props.write_text(
                props_text.rstrip() + "\n\norg.gradle.daemon=false\n",
                encoding="utf-8",
            )
    print(f"Extracted Android build template to {build_dir}")


def ensure_play_preset(package_id: str, ks_path: Path, alias: str, password: str) -> None:
    """Add `Android Play` release AAB preset (`preset.1`) and credentials."""
    presets_path = ROOT / "export_presets.cfg"
    cfg = presets_path.read_text(encoding="utf-8")
    if 'name="Android Play"' not in cfg:
        idx = cfg.index("[preset.0]")
        p0 = cfg[idx:]
        p1 = p0.replace("[preset.0]", "[preset.1]").replace("[preset.0.options]", "[preset.1.options]")
        replacements = {
            'name="Android"': 'name="Android Play"',
            'export_path="build/cats.apk"': 'export_path="build/cats.aab"',
            "gradle_build/use_gradle_build=false": "gradle_build/use_gradle_build=true",
            "gradle_build/export_format=0": "gradle_build/export_format=1",
            'version/name=""': 'version/name="0.1.0"',
            'package/unique_name="com.example.$genname"': f'package/unique_name="{package_id}"',
            'package/name=""': 'package/name="Cats"',
        }
        for old, new in replacements.items():
            if old not in p1:
                raise RuntimeError(f"Expected key not found in preset.0: {old}")
            p1 = p1.replace(old, new, 1)
        presets_path.write_text(cfg.rstrip() + "\n\n" + p1, encoding="utf-8")
        print("Added [preset.1] 'Android Play' to export_presets.cfg")
    else:
        print("[preset.1] 'Android Play' already present in export_presets.cfg")

    cred_path = ROOT / ".godot" / "export_credentials.cfg"
    cred_path.parent.mkdir(parents=True, exist_ok=True)
    cred = cred_path.read_text(encoding="utf-8") if cred_path.exists() else ""
    if "[preset.1]" not in cred:
        ks_fwd = str(ks_path).replace("\\", "/")
        block = (
            "\n[preset.1]\n\n"
            'script_encryption_key=""\n\n'
            "[preset.1.options]\n\n"
            'keystore/debug=""\n'
            'keystore/debug_user=""\n'
            'keystore/debug_password=""\n'
            f'keystore/release="{ks_fwd}"\n'
            f'keystore/release_user="{alias}"\n'
            f'keystore/release_password="{password}"\n'
        )
        cred_path.write_text(cred.rstrip() + "\n" + block, encoding="utf-8")
        print("Added [preset.1] keystore credentials to .godot/export_credentials.cfg")
    else:
        print("[preset.1] credentials already present in .godot/export_credentials.cfg")


def main() -> int:
    parser = argparse.ArgumentParser(description="Configure Godot Android Play AAB export.")
    parser.add_argument("--package-id", default="com.vibrunazo.cats")
    parser.add_argument("--alias", default="cats_upload")
    parser.add_argument("--keystore", default=str(DEFAULT_KEYSTORE_DIR / "cats-upload.jks"))
    parser.add_argument("--keytool", default=str(DEFAULT_KEYTOOL))
    parser.add_argument("--template-zip", default=str(DEFAULT_TEMPLATE_ZIP))
    args = parser.parse_args()

    ks_path = Path(args.keystore)
    password = generate_keystore(ks_path, args.alias, args.package_id, Path(args.keytool))
    extract_android_template(Path(args.template_zip))
    ensure_play_preset(args.package_id, ks_path, args.alias, password)
    return 0


if __name__ == "__main__":
    sys.exit(main())
