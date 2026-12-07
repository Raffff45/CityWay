"""Railway entrypoint. Never silently store user data on an ephemeral filesystem."""
import os
from pathlib import Path
from server import Server

def main():
    mount = os.environ.get("RAILWAY_VOLUME_MOUNT_PATH")
    if not mount:
        raise SystemExit("Attach a persistent Railway Volume at /data before starting.")
    directory = Path(mount)
    if not directory.is_absolute() or not directory.is_dir():
        raise SystemExit("Persistent volume directory is unavailable.")
    database = directory / "cityway-community.sqlite"
    port = int(os.environ.get("PORT", "8080"))
    server = Server(("0.0.0.0", port), str(database))
    print(f"CityWay API listening on port {port}", flush=True)
    try:
        server.serve_forever()
    finally:
        server.server_close()

if __name__ == "__main__":
    main()
