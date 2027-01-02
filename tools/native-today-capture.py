#!/usr/bin/env python3
"""Fail-closed extraction of named, synthetic Today UI attachments only."""
import hashlib
import json
import os
import re
import stat
import struct
import sys
import zlib
from datetime import datetime, timezone
from pathlib import Path

TESTS = {
    "testFiveDailiesStayBalanced": (
        "20-dailies-new", "21-dailies-locked", "22-dailies-started",
        "24-dailies-cleared", "25-dailies-extras", "25-dailies-extras-all",
    ),
    "testTodayOrbitMissionAndStreakReward": (
        "20-today-orbit-mission", "20-today-orbit-continue-separated",
        "22-today-orbit-partial", "24-today-orbit-earned",
    ),
    "testDailiesAtLargerTextSizes": (
        "26-dailies-largest-ordinary-text", "27-dailies-accessibility-text",
        "27-today-orbit-accessibility-mission",
    ),
}
MAX_IMAGE = 8 * 1024 * 1024
MAX_TOTAL = 30 * 1024 * 1024
PNG = b"\x89PNG\r\n\x1a\n"


def require(condition):
    if not condition:
        raise ValueError("capture evidence rejected")


def provenance(env, source):
    require(isinstance(source, str) and re.fullmatch(r"[0-9a-f]{40}", source))
    workflow_sha = env.get("GITHUB_SHA", "")
    require(re.fullmatch(r"[0-9a-f]{40}", workflow_sha) and env.get("GITHUB_REPOSITORY_ID") == "1504612837")
    require(env.get("GITHUB_EVENT_NAME") == "workflow_dispatch" and env.get("GITHUB_RUN_ATTEMPT") == "1")
    ref = env.get("GITHUB_WORKFLOW_REF", "")
    repo, marker, path = ref.partition("/.github/workflows/")
    require(marker and repo.lower() in ("mohan-pednekar-studio/puzzall", "mohanpednekar/puzzall")
            and path == "native-validation.yml@refs/heads/main")
    # Both the actual pinned signed Dev source and this UTC calendar day are explicitly
    # approved. A forgotten approval cannot recur when the short-retention artifact expires.
    day = datetime.now(timezone.utc).date().isoformat()
    require(env.get("CAPTURE_APPROVAL") == f"{source}:{day}")
    run, dev_run = env.get("GITHUB_RUN_ID", ""), env.get("CAPTURE_DEV_RUN", "")
    require(re.fullmatch(r"[1-9][0-9]{0,19}", run) and re.fullmatch(r"[1-9][0-9]{0,19}", dev_run) and run != dev_run)
    version, build = env.get("CAPTURE_DEV_VERSION", ""), env.get("CAPTURE_DEV_BUILD", "")
    require(re.fullmatch(r"[0-9]+(?:\.[0-9]+){1,2}", version) and re.fullmatch(r"[1-9][0-9]{0,11}", build))
    return {"sourceSha": source, "workflowSha": workflow_sha, "runId": run, "runAttempt": 1,
            "approvalDateUTC": day, "devRunId": dev_run, "devVersion": version, "devBuild": build}


def eligible(response, source, env):
    provenance(env, source)
    require(isinstance(response, dict) and type(response.get("total_count")) is int)
    artifacts = response.get("artifacts")
    require(isinstance(artifacts, list) and response["total_count"] == len(artifacts) <= 100)
    expected = f"nightly-today-captures-{source}"
    require(all(isinstance(a, dict) and a.get("name") == expected for a in artifacts))
    # A prior exact-name artifact, even expired, fences repeat capture.
    require(not artifacts)


def read_regular(path, limit):
    path = Path(path)
    require(not path.is_symlink() and path.is_file())
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW), "rb") as file:
        status = os.fstat(file.fileno())
        require(stat.S_ISREG(status.st_mode) and status.st_nlink == 1 and 0 < status.st_size <= limit)
        data = file.read(limit + 1)
        require(len(data) == status.st_size)
    return data


def load_json(path, limit=2 * 1024 * 1024):
    return json.loads(read_regular(path, limit))


def screen_device(devices, device_id):
    require(re.fullmatch(r"[A-Fa-f0-9]{8}(?:-[A-Fa-f0-9]{4}){3}-[A-Fa-f0-9]{12}", device_id))
    require(isinstance(devices, dict) and isinstance(devices.get("devices"), dict))
    rows = [(runtime, d) for runtime, entries in devices["devices"].items() for d in entries
            if d.get("udid") == device_id]
    require(len(rows) == 1)
    runtime, device = rows[0]
    require(re.fullmatch(r"com\.apple\.CoreSimulator\.SimRuntime\.iOS-(?:2[7-9]|[3-9][0-9])(?:-[0-9]+)*", runtime))
    type_id = device.get("deviceTypeIdentifier", "")
    prefix = "com.apple.CoreSimulator.SimDeviceType."
    require(device.get("isAvailable") is True and re.fullmatch(r"com\.apple\.CoreSimulator\.SimDeviceType\.iPhone-[A-Za-z0-9-]+", type_id))
    # Custom simulator names remain private; publish only the canonical type.
    require(isinstance(device.get("name"), str) and bool(device["name"]))
    return {"model": type_id.removeprefix(prefix).replace("-", " "), "runtime": runtime}, device_id, device["name"]


def sanitize_png(data):
    """Retain actual pixel stream and bounded color primitives; discard opaque metadata."""
    require(data.startswith(PNG) and len(data) <= MAX_IMAGE)
    offset = 8
    width = height = depth = color = 0
    seen = set()
    output = bytearray(PNG)
    compressed = bytearray()
    profile_removed = False
    omitted = False
    ended_idat = False
    while offset + 12 <= len(data):
        length, kind = struct.unpack_from(">I4s", data, offset)
        end = offset + 12 + length
        require(end <= len(data))
        body = data[offset + 8:end - 4]
        crc, = struct.unpack_from(">I", data, end - 4)
        require(zlib.crc32(kind + body) == crc)
        require(re.fullmatch(rb"[A-Za-z]{4}", kind))
        retain = True
        if b"IDAT" in seen and kind != b"IDAT":
            ended_idat = True
        if not seen:
            require(kind == b"IHDR" and length == 13)
            width, height, depth, color, compression, filtering, interlace = struct.unpack(">IIBBBBB", body)
            require(0 < width <= 4096 and 0 < height <= 4096)
            # Actual iPhone screenshots are noninterlaced RGB/RGBA. Other formats
            # are withheld rather than accepting an opaque alternate pixel stream.
            require(depth in (8, 16) and color in (2, 6) and compression == filtering == interlace == 0)
        elif kind == b"IDAT":
            require(b"IEND" not in seen and not ended_idat)
            compressed += body
        elif kind == b"IEND":
            require(length == 0 and end == len(data) and b"IDAT" in seen)
        elif kind == b"gAMA":
            require(length == 4 and kind not in seen and b"IDAT" not in seen and 10000 <= struct.unpack(">I", body)[0] <= 100000)
        elif kind == b"cHRM":
            require(length == 32 and kind not in seen and b"IDAT" not in seen)
            xy = struct.unpack(">8I", body)
            require(all(x <= 100000 for x in xy) and all(xy[i] + xy[i+1] <= 100000 for i in range(0, 8, 2)))
        elif kind == b"sRGB":
            require(length == 1 and body[0] <= 3 and kind not in seen and b"IDAT" not in seen)
        elif kind == b"tRNS":
            require(color == 2 and length == 6 and kind not in seen and b"IDAT" not in seen)
        else:
            # Never deliver text, EXIF, arbitrary private chunks, or compressed
            # ICC profiles. No pixel data changes; absent ICC may alter wide-gamut
            # color interpretation, documented in sanitized capture metadata.
            require(kind[0:1].islower() and kind != b"acTL" and kind != b"fcTL" and kind != b"fdAT")
            retain = False
            omitted = True
            profile_removed |= kind == b"iCCP"
        seen.add(kind)
        if retain:
            output += data[offset:end]
        offset = end
        if kind == b"IEND":
            channels = 3 if color == 2 else 4
            row = 1 + width * channels * (depth // 8)
            expected = row * height
            require(expected <= 64 * 1024 * 1024)
            decoder = zlib.decompressobj()
            pixels = decoder.decompress(compressed, expected + 1)
            require(decoder.eof and not decoder.unused_data and not decoder.unconsumed_tail)
            require(len(pixels) == expected and all(pixels[i] <= 4 for i in range(0, expected, row)))
            return bytes(output), (width, height), profile_removed, omitted
    raise ValueError("incomplete PNG")


def readable_name_match(value, expected):
    """Exact explicit name, or the documented XCTest readable-name UUID suffix."""
    if value in (expected, expected + ".png"):
        return True, None
    if not isinstance(value, str):
        return False, None
    matched = re.fullmatch(re.escape(expected) +
                           r"_0_([0-9A-Fa-f]{8}(?:-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12})\.png", value)
    if not matched or matched[1] == "00000000-0000-0000-0000-000000000000":
        return False, None
    return True, matched[1].lower()


def selected_images(raw, device_name, device_id):
    raw = Path(raw)
    require(raw.is_dir() and not raw.is_symlink())
    result = {}
    used_readable_ids = set()
    total = 0
    expected_dimensions = None
    for method, names in TESTS.items():
        folder = raw / method
        require(folder.is_dir() and not folder.is_symlink())
        rows = load_json(folder / "manifest.json")
        identifier = f"NavigationTourTests/{method}()"
        require(isinstance(rows, list) and len(rows) == 1 and isinstance(rows[0], dict))
        require(rows[0].get("testIdentifier") == identifier and isinstance(rows[0].get("attachments"), list))
        attachments = rows[0]["attachments"]
        require(all(isinstance(a, dict) for a in attachments))
        used = set()
        for name in names:
            matches = []
            for item in attachments:
                matched, readable_id = readable_name_match(item.get("suggestedHumanReadableName"), name)
                if matched:
                    matches.append((item, readable_id))
            require(len(matches) == 1)
            attachment, readable_id = matches[0]
            if readable_id is not None:
                require(readable_id not in used_readable_ids)
                used_readable_ids.add(readable_id)
            require(attachment.get("isAssociatedWithFailure", False) is False)
            # Even a single simulator command is not enough to guess the
            # attachment's origin if the export schema omits both identities.
            require("deviceId" in attachment or "deviceName" in attachment)
            if "deviceId" in attachment:
                require(attachment["deviceId"] == device_id)
            if "deviceName" in attachment:
                require(attachment["deviceName"] == device_name)
            filename = attachment.get("exportedFileName")
            require(isinstance(filename, str) and re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,179}\.png", filename))
            require(filename not in used)
            used.add(filename)
            data = read_regular(folder / filename, MAX_IMAGE)
            sanitized, size, profile_removed, metadata_removed = sanitize_png(data)
            if expected_dimensions is None:
                expected_dimensions = size
            require(size == expected_dimensions)
            total += len(data)
            require(total <= MAX_TOTAL and name not in result)
            result[name] = (sanitized, identifier, size, profile_removed, metadata_removed)
    return result


def collect(raw, output, device_json, device_id, source, env):
    identity = provenance(env, source)
    device, uuid, private_name = screen_device(load_json(device_json), device_id)
    result = selected_images(raw, private_name, uuid)
    output = Path(output)
    # Validate every selected image before creating an uploadable directory.
    require(not output.exists() and not output.is_symlink())
    output.mkdir(mode=0o700)
    metadata = {"schema": 1, **identity, "device": device, "images": [],
                "colorCaveat": "Pixel stream unchanged; removed opaque ICC profiles can alter wide-gamut color interpretation."}
    for name, (data, identifier, (width, height), profile_removed, metadata_removed) in result.items():
        filename = name + ".png"
        (output / filename).write_bytes(data)
        metadata["images"].append({"file": filename, "test": identifier, "width": width,
                                   "height": height, "sha256": hashlib.sha256(data).hexdigest(),
                                   "metadataRemoved": metadata_removed, "colorProfileRemoved": profile_removed})
    (output / "capture.json").write_text(json.dumps(metadata, sort_keys=True, indent=2) + "\n")


def main(argv):
    if len(argv) == 4 and argv[1] == "eligible":
        eligible(load_json(argv[2]), argv[3], os.environ)
    elif len(argv) == 7 and argv[1] == "collect":
        collect(argv[2], argv[3], argv[4], argv[5], argv[6], os.environ)
    else:
        raise ValueError("unexpected capture command")


if __name__ == "__main__":
    try:
        main(sys.argv)
    except (ValueError, TypeError, KeyError, AttributeError, OSError, struct.error, zlib.error):
        sys.exit("Optional Today capture withheld: invalid or unavailable evidence.")
