"""Build and package the Windows x64 application, including its WebView2 loader."""
import argparse
import json
from pathlib import Path
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent


def package(target):
    args = ["cargo", "build", "--locked", "--release", "--target", target,
            "--message-format=json-render-diagnostics"]
    result = subprocess.run(args, cwd=ROOT, stdout=subprocess.PIPE, text=True, check=True)
    exe = loader = None
    for line in result.stdout.splitlines():
        msg = json.loads(line)
        if msg["reason"] == "compiler-artifact" and msg.get("executable") and msg["target"]["name"] == "cafe-may":
            exe = Path(msg["executable"])
        if msg["reason"] == "build-script-executed" and "webview2-com-sys" in msg["package_id"]:
            loader = Path(msg["out_dir"]) / "x64" / "WebView2Loader.dll"
    if not exe or not loader or not exe.is_file() or not loader.is_file():
        raise RuntimeError("Cargo did not produce the expected x64 application and WebView2 loader")
    dist = ROOT / "dist"
    dist.mkdir(exist_ok=True)
    archive = dist / "CafeMay-1.1-Windows11-x64.zip"
    with tempfile.TemporaryDirectory(dir=dist) as temp:
        pending = Path(temp) / archive.name
        with zipfile.ZipFile(pending, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as bundle:
            for path, name in [(exe, "CafeMay.exe"), (loader, loader.name),
                               (ROOT / "Kiem-tra-Windows.cmd", "Kiem-tra-Windows.cmd"),
                               (ROOT / "README.md", "HUONG-DAN.txt"),
                               (ROOT.parent / "Assets/Fonts/OFL.txt", "Itim-OFL.txt")]:
                bundle.write(path, name)
        with zipfile.ZipFile(pending) as bundle:
            if bundle.testzip():
                raise RuntimeError("ZIP checksum verification failed")
        pending.replace(archive)
    print(archive)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--target", choices=["x86_64-pc-windows-msvc", "x86_64-pc-windows-gnullvm"],
                        default="x86_64-pc-windows-msvc")
    package(parser.parse_args().target)
