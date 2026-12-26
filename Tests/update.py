"""Run Sparkle's background update in a throwaway .app after Scripts/appcast.sh."""
import argparse
import contextlib
import filecmp
import functools
import http.server
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import threading
import time
import uuid

root = Path(__file__).resolve().parents[1]
dist = root / "dist"
release = dist / "Bowtie.app/Contents"


def run(*args):
    subprocess.run(args, check=True, cwd=root, timeout=90)


@contextlib.contextmanager
def local_feed(folder, version):
    folder.mkdir()
    serve = functools.partial(http.server.SimpleHTTPRequestHandler, directory=folder)
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), serve)
    url = f"http://127.0.0.1:{server.server_port}/"
    archive = f"Bowtie-{version}.zip"
    shutil.copyfile(dist / archive, folder / archive)
    feed = (dist / "appcast.xml").read_text()
    prefix = f"https://github.com/samsaturn007-git/Bowtie/releases/download/v{version}/"
    assert prefix + archive in feed
    shutil.copyfile(dist / "appcast.xml", folder / "appcast.xml")
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        yield url + "appcast.xml"
    finally:
        server.shutdown()
        server.server_close()


def test(directory, published):
    info = plistlib.loads((release / "Info.plist").read_bytes())
    version = info["CFBundleShortVersionString"]
    domain = "app.bowtie.update-test." + str(uuid.uuid4())
    info["SUDefaultsDomain"] = domain
    info["CFBundleVersion"] = str(int(info["CFBundleVersion"]) - 1)
    info["CFBundleShortVersionString"] = "1.99.0"
    info.pop("CFBundleURLTypes", None)
    app = directory / "Bowtie.app"
    contents = app / "Contents"
    binary = contents / "MacOS/Bowtie"
    binary.parent.mkdir(parents=True)
    run("ditto", release / "Frameworks", contents / "Frameworks")
    run("clang", "-fobjc-arc", "-framework", "Cocoa", "-F", contents / "Frameworks",
        "-framework", "Sparkle", "-Wl,-rpath,@executable_path/../Frameworks",
        "Tests/UpdateHost.m", "-o", binary)
    feed = contextlib.nullcontext(info["SUFeedURL"]) if published else local_feed(directory / "feed", version)
    try:
        with feed as url:
            info["SUFeedURL"] = url
            if not published:
                info["NSAppTransportSecurity"] = {"NSAllowsLocalNetworking": True}
            (contents / "Info.plist").write_bytes(plistlib.dumps(info))
            run("codesign", "--force", "-s", "-", app)
            run(binary)
            for _ in range(160):
                if binary.exists() and filecmp.cmp(binary, release / "MacOS/Bowtie", shallow=False):
                    break
                time.sleep(.25)
            else:
                raise RuntimeError("Sparkle did not install the expected binary")
            for path in ["Info.plist", "Helpers/BowtieWindows"]:
                assert filecmp.cmp(contents / path, release / path, shallow=False), path
            run("codesign", "--verify", "--strict", "--deep", app)
            print("Automatic download, install on quit, binary comparison and signature checks passed")
    finally:
        subprocess.run(["defaults", "delete", domain], stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--published", action="store_true", help="Use the public feed and GitHub archive")
    args = parser.parse_args()
    if subprocess.run(["pgrep", "-x", "Bowtie"], stdout=subprocess.DEVNULL).returncode == 0:
        raise SystemExit("Quit Bowtie before testing updates.")
    with tempfile.TemporaryDirectory(dir=root / ".build", prefix="update-") as folder:
        test(Path(folder).resolve(), args.published)
