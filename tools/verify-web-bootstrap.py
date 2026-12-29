"""Verify only the one approved, already checked PentaStellar beta staging artifact."""
import hashlib
import json
from pathlib import Path, PurePosixPath
import stat
import sys
import zipfile

SOURCE = "b0821111ab714f2621ce918ae11d6eb13225e127"
RUN = 52325053289
ARTIFACT = 18061954143
REPOSITORY = 1504612837
DIGEST = "c4dfb9a2b5de1b0a259dd3095259b5a207d1de1669bd65174a6605f680fbc30a"
SIZE = 27219413


def require(condition, message):
    if not condition:
        raise ValueError(message)


def verify_metadata(run, artifacts):
    require(
        all(run.get(k) == v for k, v in {
            "id": RUN, "path": ".github/workflows/web-preview.yml",
            "status": "completed", "conclusion": "success", "event": "push",
            "head_branch": "main", "head_sha": SOURCE, "run_attempt": 1,
        }.items()) and run.get("repository", {}).get("id") == REPOSITORY
        and run.get("head_repository", {}).get("id") == REPOSITORY,
        "Unexpected workflow run",
    )
    items = artifacts.get("artifacts", [])
    require(len(items) == 1 and artifacts.get("total_count") == 1, "Unexpected artifact list")
    item = items[0]
    require(
        all(item.get(k) == v for k, v in {
            "id": ARTIFACT, "name": "sutark-public-site", "size_in_bytes": SIZE,
            "digest": "sha256:" + DIGEST, "expired": False,
        }.items()) and all(item.get("workflow_run", {}).get(k) == v for k, v in {
            "id": RUN, "head_sha": SOURCE, "head_branch": "main",
            "repository_id": REPOSITORY, "head_repository_id": REPOSITORY,
        }.items()), "Unexpected artifact provenance",
    )


def checked_entries(archive):
    entries = archive.infolist()
    require(0 < len(entries) <= 100 and sum(e.file_size for e in entries) <= 32 * 1024 * 1024,
            "Unexpected archive size")
    names = set()
    for entry in entries:
        name = entry.filename
        path = PurePosixPath(name)
        mode = (entry.external_attr >> 16) & 0o170000
        require(
            name == str(path) and not path.is_absolute() and ".." not in path.parts
            and ".git" not in path.parts and not any(c in name for c in "\\\x00")
            and name not in names and not entry.is_dir()
            and mode in (0, stat.S_IFREG) and not name.endswith(".wasm")
            and entry.file_size < 25 * 1024 * 1024,
            "Unsafe or duplicate member: " + repr(name),
        )
        names.add(name)
    require(archive.testzip() is None, "Corrupt archive member")
    return entries


def verify_payload(archive):
    read = archive.read
    manifest = json.loads(read("web/release-features.json"))
    require(manifest == {
        "profile": "beta", "sourceSha": SOURCE, "features": {
            "releasedCatalogue": "releasedKindsV1", "devMode": False,
            "internalPuzzles": False, "mockPurchases": False, "livePurchases": False,
            "testAds": False, "liveAds": False, "rankedCompetition": False,
            "localLeaguePractice": True, "nativeSync": False,
        }
    }, "Non-beta feature manifest")
    worker = read("web/service-worker.js").decode()
    checks, _ = json.JSONDecoder().raw_decode(worker.split("CHECKS=", 1)[1])
    require(len(checks) > 0, "Missing worker checks")
    for name, digest in checks.items():
        require(name.startswith("./") and hashlib.sha256(read("web/" + name[2:])).hexdigest() == digest,
                "Worker integrity mismatch: " + name)
    require(b"Cache-Control: no-cache, no-transform" in read("_headers"), "Missing no-transform protection")
    require(b'name="pentastellar-h5-test-publisher"' not in read("web/index.html"), "Internal publisher enabled")
    return len(checks)


def main():
    run, artifacts, archive_path, destination = map(Path, sys.argv[1:])
    verify_metadata(json.loads(run.read_text()), json.loads(artifacts.read_text()))
    require(archive_path.stat().st_size == SIZE and
            hashlib.sha256(archive_path.read_bytes()).hexdigest() == DIGEST,
            "Archive SHA-256 mismatch")
    with zipfile.ZipFile(archive_path) as archive:
        entries = checked_entries(archive)
        checks = verify_payload(archive)
        destination.mkdir(parents=False, exist_ok=False)
        for entry in entries:
            target = (destination / entry.filename).resolve()
            if not target.is_relative_to(destination.resolve()):
                raise ValueError("Archive member escaped destination")
            target.parent.mkdir(parents=True, exist_ok=True)
            with target.open("xb") as handle:
                handle.write(archive.read(entry))
    print(f"Verified exact run {RUN}, artifact {ARTIFACT}, {len(entries)} files, {checks} worker hashes.")


if __name__ == "__main__":
    main()
