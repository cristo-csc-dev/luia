"""Run on a Codemagic macOS worker; no SSH or signing required."""

import json
import os
from pathlib import Path
import struct
import subprocess
import tempfile
import zipfile


def run(*args, **kwargs):
    return subprocess.run(args, check=True, text=True, **kwargs)


def run_logged(args, log_path, env, secrets):
    """Keep Flutter diagnostics in both the build console and artifacts."""
    with log_path.open("w", encoding="utf-8") as log:
        with subprocess.Popen(args, env=env, stdout=subprocess.PIPE,
                              stderr=subprocess.STDOUT, text=True,
                              encoding="utf-8", errors="replace") as process:
            for line in process.stdout:
                for secret in secrets:
                    if secret:
                        line = line.replace(secret, "[REDACTED]")
                log.write(line)
                log.flush()
                print(line, end="", flush=True)
            code = process.wait()
    if code:
        raise SystemExit(f"flutter drive falló con código {code}. "
                         f"Consulta el error anterior o el artifact {log_path.name}.")


def main():
    credentials = {key: os.environ.get(key, "") for key in
                   ("SCREENSHOT_EMAIL", "SCREENSHOT_PASSWORD")}
    if not all(credentials.values()):
        raise SystemExit("Configura SCREENSHOT_EMAIL y SCREENSHOT_PASSWORD "
                         "en el grupo screenshots de Codemagic.")
    root = Path(__file__).resolve().parent.parent
    os.chdir(root)
    logs = root / "build/screenshot-logs"
    logs.mkdir(parents=True, exist_ok=True)
    devices = json.loads(run("xcrun", "simctl", "list", "devices", "available",
                             "--json", capture_output=True).stdout)
    (logs / "simulators.json").write_text(json.dumps(devices, indent=2))
    available = [device for runtime, entries in devices["devices"].items()
                 if ".iOS-" in runtime for device in entries
                 if device.get("isAvailable")]
    targets = {
        "iphone-dynamic-island-medium": (
            ["iPhone 17 Pro", "iPhone 17", "iPhone 16 Pro", "iPhone 16",
             "iPhone 15 Pro", "iPhone 15", "iPhone 14 Pro"],
            {(1179, 2556), (1206, 2622)}),
        "ipad-13": (
            ["iPad Pro 13-inch (M5)", "iPad Pro 13-inch (M4)",
             "iPad Air 13-inch (M3)", "iPad Air 13-inch (M2)"],
            {(2064, 2752), (2048, 2732)}),
    }
    # Keep secrets outside the checkout and artifact directories; do not print them.
    with tempfile.TemporaryDirectory(prefix="luia-screenshots-") as temporary:
        defines = Path(temporary) / "defines.json"
        defines.write_text(json.dumps(credentials))
        defines.chmod(0o600)
        for category, (names, sizes) in targets.items():
            device = next((d for name in names for d in reversed(available)
                           if d["name"] == name), None)
            if device is None:
                raise SystemExit(f"No hay simulador compatible para {category}. "
                                 "Consulta screenshot-logs/simulators.json.")
            udid = device["udid"]
            print(f"Capturando {category}: {device['name']}", flush=True)
            output = root / "build/store-screenshots" / category
            output.mkdir(parents=True, exist_ok=True)
            # Remove only prior outputs of this test, so stale PNGs cannot pass validation.
            for name in ("01-inicio.png", "02-mis-listas.png"):
                (output / name).unlink(missing_ok=True)
            if device["state"] != "Booted":
                run("xcrun", "simctl", "boot", udid)
            try:
                run("xcrun", "simctl", "bootstatus", udid, "-b")
                run("xcrun", "simctl", "ui", udid, "appearance", "light")
                run("xcrun", "simctl", "status_bar", udid, "override",
                    "--time", "9:41", "--dataNetwork", "wifi", "--wifiMode",
                    "active", "--wifiBars", "3", "--batteryState", "charged",
                    "--batteryLevel", "100")
                env = dict(os.environ, SCREENSHOT_OUTPUT=str(output))
                run_logged(
                    ["flutter", "drive", "--driver=test_driver/store_screenshots_driver.dart",
                     "--target=integration_test/store_screenshots_test.dart",
                     "-d", udid, f"--dart-define-from-file={defines}"],
                    logs / f"{category}.log", env, credentials.values())
                for name in ("01-inicio.png", "02-mis-listas.png"):
                    image = output / name
                    with image.open("rb") as file:
                        header = file.read(24)
                    if header[:8] != b"\x89PNG\r\n\x1a\n":
                        raise RuntimeError(f"PNG inválido: {image}")
                    size = struct.unpack(">II", header[16:24])
                    if size not in sizes:
                        raise RuntimeError(f"Dimensiones no aceptadas: {image}: {size}")
                    print(f"OK {category}/{name}: {size}", flush=True)
            finally:
                subprocess.run(["xcrun", "simctl", "shutdown", udid], check=False)
    with zipfile.ZipFile(root / "build/store-screenshots.zip", "w",
                         zipfile.ZIP_DEFLATED) as archive:
        for image in sorted((root / "build/store-screenshots").glob("*/*.png")):
            archive.write(image, image.relative_to(root / "build/store-screenshots"))
    print("Descarga store-screenshots.zip desde Artifacts del build.")


if __name__ == "__main__":
    main()
