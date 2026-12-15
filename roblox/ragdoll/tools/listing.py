"""Update the existing Roblox root place name or submit the homepage thumbnail for moderation."""
import argparse
import json
from pathlib import Path
import time
from urllib.parse import urlencode

from run_luau import BASE, CFG, PLACE, UNIVERSE, curl


def rename():
    # Universe.displayName is read-only. The root place supplies the public name.
    name = CFG["displayName"]
    url = f"{BASE}/universes/{UNIVERSE}/places/{PLACE}?updateMask=displayName"
    result = curl("-X", "PATCH", url, "-H", "Content-Type: application/json",
                  "--data-binary", json.dumps({"displayName": name}))
    if result.get("displayName") != name:
        raise SystemExit(f"Name change unconfirmed: {result}")
    print("Updated root place name:", name)


def thumbnail():
    url = f"https://apis.roblox.com/thumbnail-personalization-api/v1/universes/{UNIVERSE}/thumbnails/uploads"
    image = Path(__file__).resolve().parents[1] / "listing" / "thumbnail.jpg"
    result = curl("-X", "POST", url, "--form", f"files=@{image};type=image/jpeg")
    operation = result.get("fileToOperationIdDict", {}).get(image.name)
    if not operation:
        raise SystemExit(f"Thumbnail upload unconfirmed: {result}")
    print("Submitted thumbnail. Operation", operation)
    for _ in range(20):
        time.sleep(3)
        status = curl(url + "/status?" + urlencode({"operationIds": operation}))
        done = status.get("uploadThumbnailStatusDict", {}).get(operation)
        if done:
            print("Thumbnail processing:", done)
            print("Select the approved image in Creator Dashboard. Existing active images were preserved.")
            return
        if status.get("errors"):
            raise SystemExit(f"Could not read upload status: {status}")
    raise SystemExit("Still processing. Check the upload in Creator Dashboard before submitting again.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=["rename", "thumbnail"])
    args = parser.parse_args()
    {"rename": rename, "thumbnail": thumbnail}[args.action]()
