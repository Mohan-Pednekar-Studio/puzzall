"""Offline synthetic parser/admission fixtures, not real screenshot evidence."""
import importlib.util
import json
import os
import struct
import subprocess
import textwrap
import tempfile
import unittest
import zlib
from datetime import datetime, timezone
from pathlib import Path

SPEC = importlib.util.spec_from_file_location("capture", Path(__file__).with_name("native-today-capture.py"))
capture = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(capture)

SHA = "a" * 40
DEVICE = "12345678-1234-1234-1234-123456789abc"
TODAY = datetime.now(timezone.utc).date().isoformat()
WORKFLOW_SHA = "b" * 40
ENV = {"GITHUB_SHA": WORKFLOW_SHA, "GITHUB_REPOSITORY_ID": "1504612837", "GITHUB_RUN_ID": "123",
       "GITHUB_RUN_ATTEMPT": "1", "GITHUB_EVENT_NAME": "workflow_dispatch",
       "GITHUB_WORKFLOW_REF": "Mohan-Pednekar-Studio/puzzall/.github/workflows/native-validation.yml@refs/heads/main",
       "CAPTURE_APPROVAL": f"{SHA}:{TODAY}", "CAPTURE_DEV_RUN": "111",
       "CAPTURE_DEV_VERSION": "0.1.0", "CAPTURE_DEV_BUILD": "227"}
MODEL = {"model": "iPhone 17 Pro", "runtime": "com.apple.CoreSimulator.SimRuntime.iOS-27-1"}


def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))


def image(width=1, height=1, metadata=b""):
    header = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    scanlines = (b"\0" + b"\0\0\0" * width) * height
    return capture.PNG + chunk(b"IHDR", header) + metadata + chunk(b"IDAT", zlib.compress(scanlines)) + chunk(b"IEND", b"")


class CaptureFixture(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.raw = self.root / "raw"
        self.raw.mkdir()
        self.device_json = self.root / "device.json"
        self.device_json.write_text(json.dumps({"devices": {MODEL["runtime"]: [
            {"udid": DEVICE, "name": "Private simulator name", "isAvailable": True,
             "deviceTypeIdentifier": "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro"}]}}))
        for method, names in capture.TESTS.items():
            folder = self.raw / method
            folder.mkdir()
            rows = []
            for index, name in enumerate(names):
                filename = f"file-{index}.png"
                (folder / filename).write_bytes(image())
                rows.append({"exportedFileName": filename, "suggestedHumanReadableName": name + ".png",
                             "deviceId": DEVICE, "deviceName": "Private simulator name", "isAssociatedWithFailure": False})
            # A screenshot from an unrelated activity and private non-image data
            # can exist locally; neither may be present in the upload directory.
            (folder / "private.log").write_text("PRIVATE NEVER SHIP")
            (folder / "other.png").write_bytes(image())
            rows.extend([{"exportedFileName": "private.log", "suggestedHumanReadableName": "console"},
                         {"exportedFileName": "other.png", "suggestedHumanReadableName": "unrelated"}])
            (folder / "manifest.json").write_text(json.dumps([
                {"testIdentifier": f"NavigationTourTests/{method}()", "attachments": rows}]))
        self.method = next(iter(capture.TESTS))

    def modify(self, change):
        path = self.raw / self.method / "manifest.json"
        data = json.loads(path.read_text())
        change(data)
        path.write_text(json.dumps(data))

    def rejected(self, change):
        change()
        with self.assertRaises((ValueError, OSError, TypeError, zlib.error)):
            capture.collect(self.raw, self.root / "output", self.device_json, DEVICE, SHA, ENV)
        self.assertFalse((self.root / "output").exists())

    def test_optional_capture_preparation_does_not_stop_mandatory_test(self):
        workflow = (Path(__file__).resolve().parent.parent / ".github/workflows/native-tests.yml").read_text()
        start = workflow.index("          result_args=()")
        end = workflow.index("\n          xcodebuild -project ios/Puzzall.xcodeproj", start)
        block = textwrap.dedent(workflow[start:end])
        self.assertIn("steps.ios-tests.outputs.capture_ready == 'true'", workflow)
        for failure in ("inventory", "device_write", "output_write", "existing_result", "broken_result_symlink", "disabled", "none"):
            with self.subTest(failure=failure):
                temp = self.root / failure
                temp.mkdir()
                output = temp / "output"
                if failure == "device_write":
                    (temp / "today-capture-device-id").mkdir()
                if failure == "output_write":
                    output.mkdir()
                if failure == "existing_result":
                    (temp / "ios-today-123-1.xcresult").mkdir()
                if failure == "broken_result_symlink":
                    (temp / "ios-today-123-1.xcresult").symlink_to(temp / "absent")
                env = {**os.environ, "CAPTURE_TODAY": "" if failure == "disabled" else "true", "RUNNER_TEMP": str(temp),
                       "DEVICE_ID": DEVICE, "GITHUB_RUN_ID": "123", "GITHUB_RUN_ATTEMPT": "1",
                       "GITHUB_OUTPUT": str(output), "FAIL_INVENTORY": "true" if failure == "inventory" else "false"}
                run = subprocess.run(["bash", "-e", "-o", "pipefail", "-c",
                                      'xcrun() { [[ "$FAIL_INVENTORY" != true ]] && printf "{}"; }\n'
                                      + block + '\nprintf "mandatory-test-run:%s\\n" "${#result_args[@]}"'],
                                     env=env, capture_output=True, text=True)
                self.assertEqual(run.returncode, 0, run.stderr)
                self.assertIn("mandatory-test-run:2" if failure == "none" else "mandatory-test-run:0", run.stdout)
                if failure == "none":
                    self.assertEqual(output.read_text(), "capture_ready=true\n")
                elif output.is_file():
                    self.assertNotIn("capture_ready=true", output.read_text())

    def test_exact_one_capture_only(self):
        capture.collect(self.raw, self.root / "output", self.device_json, DEVICE, SHA, ENV)
        output = self.root / "output"
        names = {name + ".png" for names in capture.TESTS.values() for name in names}
        self.assertEqual({p.name for p in output.iterdir()}, names | {"capture.json"})
        data = json.loads((output / "capture.json").read_text())
        self.assertEqual(data["sourceSha"], SHA)
        self.assertEqual(data["workflowSha"], WORKFLOW_SHA)
        self.assertEqual(data["devRunId"], "111")
        self.assertEqual(data["devBuild"], "227")
        self.assertEqual(data["approvalDateUTC"], TODAY)
        self.assertEqual(data["runId"], "123")
        self.assertEqual(data["device"], MODEL)
        self.assertEqual(len(data["images"]), 13)
        self.assertNotIn(DEVICE, (output / "capture.json").read_text())
        self.assertNotIn("PRIVATE", (output / "capture.json").read_text())
        self.assertNotIn("Private simulator name", (output / "capture.json").read_text())

    def test_eligibility_exact_source_and_no_prior_artifact(self):
        capture.eligible({"total_count": 0, "artifacts": []}, SHA, ENV)
        for response in [
            {"total_count": 1, "artifacts": []},
            {"total_count": 1, "artifacts": [{"name": "nightly-today-captures-" + SHA, "expired": True}]},
            {"total_count": 1, "artifacts": [{"name": "different"}]},
            {"total_count": False, "artifacts": []}, {"artifacts": []},
        ]:
            with self.assertRaises(ValueError):
                capture.eligible(response, SHA, ENV)
        for env in ({**ENV, "GITHUB_RUN_ATTEMPT": "2"}, {**ENV, "GITHUB_SHA": "bad"},
                    {**ENV, "GITHUB_REPOSITORY_ID": "1"}, {**ENV, "GITHUB_RUN_ID": "bad"},
                    {**ENV, "CAPTURE_APPROVAL": f"{WORKFLOW_SHA}:{TODAY}"},
                    {**ENV, "CAPTURE_APPROVAL": f"{SHA}:2000-01-01"},
                    {**ENV, "GITHUB_WORKFLOW_REF": ENV["GITHUB_WORKFLOW_REF"].replace("native-validation", "testflight")},
                    {**ENV, "CAPTURE_DEV_RUN": ""}, {**ENV, "CAPTURE_DEV_BUILD": ""},
                    {**ENV, "GITHUB_EVENT_NAME": "push"}):
            with self.assertRaises(ValueError):
                capture.eligible({"total_count": 0, "artifacts": []}, SHA, env)

    def test_missing_or_wrong_identifier(self):
        self.rejected(lambda: self.modify(lambda m: m[0].update(testIdentifier="OtherTests/test()")))

    def test_canonical_xctest_readable_suffix_allows_only_named_attachments(self):
        counter = 0
        for method, names in capture.TESTS.items():
            path = self.raw / method / "manifest.json"
            rows = json.loads(path.read_text())
            for index, name in enumerate(names):
                counter += 1
                suffix = f"12345678-ABCD-4000-8000-{counter:012x}"
                rows[0]["attachments"][index]["suggestedHumanReadableName"] = f"{name}_0_{suffix}.png"
            path.write_text(json.dumps(rows))
        capture.collect(self.raw, self.root / "output", self.device_json, DEVICE, SHA, ENV)
        output = self.root / "output"
        names = {name + ".png" for names in capture.TESTS.values() for name in names}
        self.assertEqual({p.name for p in output.iterdir()}, names | {"capture.json"})
        self.assertTrue(all((output / name).read_bytes() == image() for name in names))

    def test_noncanonical_readable_suffixes_rejected(self):
        name = capture.TESTS[self.method][0]
        suffix = "12345678-ABCD-4000-8000-123456789abc"
        for value in (name + "_0_arbitrary.png", name + "_1_" + suffix + ".png",
                      name + "_0_" + suffix + ".png.extra", name + "_0_" + suffix + "_0_" + suffix + ".png",
                      "../" + name + "_0_" + suffix + ".png", "other-" + name + "_0_" + suffix + ".png",
                      name + "_0_" + suffix + "/extra.png", name + "_0_00000000-0000-0000-0000-000000000000.png",
                      name + "_0_" + suffix + ".jpg"):
            with self.subTest(value=value):
                self.rejected(lambda: self.modify(lambda m: m[0]["attachments"][0].update(suggestedHumanReadableName=value)))

    def test_duplicate_canonical_readable_name_rejected(self):
        name = capture.TESTS[self.method][0]
        def add(rows):
            duplicate = dict(rows[0]["attachments"][0])
            duplicate["suggestedHumanReadableName"] = name + "_0_12345678-ABCD-4000-8000-123456789abc.png"
            rows[0]["attachments"].append(duplicate)
        self.rejected(lambda: self.modify(add))

    def test_reused_readable_uuid_across_selected_names_rejected(self):
        names = capture.TESTS[self.method]
        def reuse(rows):
            rows[0]["attachments"][0]["suggestedHumanReadableName"] = names[0] + "_0_12345678-ABCD-4000-8000-123456789abc.png"
            rows[0]["attachments"][1]["suggestedHumanReadableName"] = names[1] + "_0_12345678-abcd-4000-8000-123456789abc.png"
        self.rejected(lambda: self.modify(reuse))

    def test_missing_exact_name(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"].pop(0)))

    def test_duplicate_exact_name(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"].append(dict(m[0]["attachments"][0]))))

    def test_wrong_device(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"][0].update(deviceId="wrong")))

    def test_failure_attachment(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"][0].update(isAssociatedWithFailure=True)))

    def test_malformed_failure_flag(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"][0].update(isAssociatedWithFailure="true")))

    def test_missing_device_identity(self):
        def remove_identity(rows):
            attachment = rows[0]["attachments"][0]
            del attachment["deviceId"]
            del attachment["deviceName"]
        self.rejected(lambda: self.modify(remove_identity))

    def test_path_escape(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"][0].update(exportedFileName="../outside.png")))

    def test_reused_image_alias(self):
        self.rejected(lambda: self.modify(lambda m: m[0]["attachments"][1].update(exportedFileName="file-0.png")))

    def test_symlink(self):
        target = self.raw / self.method / "file-0.png"
        def change():
            target.unlink()
            target.symlink_to(self.raw / self.method / "file-1.png")
        self.rejected(change)

    def test_hardlink(self):
        target = self.raw / self.method / "file-0.png"
        def change():
            target.unlink()
            os.link(self.raw / self.method / "file-1.png", target)
        self.rejected(change)

    def test_bad_png(self):
        target = self.raw / self.method / "file-0.png"
        self.rejected(lambda: target.write_bytes(image()[:-1]))

    def test_unexpected_size(self):
        target = self.raw / self.method / "file-0.png"
        self.rejected(lambda: target.write_bytes(image(width=2)))

    def test_text_and_opaque_icc_metadata_removed_without_pixel_reencode(self):
        target = self.raw / self.method / "file-0.png"
        private = b"PRIVATE_FIXTURE_NOT_IMAGE_DATA"
        target.write_bytes(image(metadata=chunk(b"tEXt", private) +
                                 chunk(b"iCCP", b"PRIVATE_NAME\0\0" + zlib.compress(private))))
        capture.collect(self.raw, self.root / "output", self.device_json, DEVICE, SHA, ENV)
        output = self.root / "output"
        name = capture.TESTS[self.method][0] + ".png"
        self.assertEqual((output / name).read_bytes(), image(), "exact original pixel stream, no private metadata")
        metadata = json.loads((output / "capture.json").read_text())
        record = next(x for x in metadata["images"] if x["file"] == name)
        self.assertTrue(record["metadataRemoved"])
        self.assertTrue(record["colorProfileRemoved"])
        self.assertIn("wide-gamut", metadata["colorCaveat"])

    def test_invalid_color_metadata_rejected(self):
        target = self.raw / self.method / "file-0.png"
        self.rejected(lambda: target.write_bytes(image(metadata=chunk(b"gAMA", b"PRIVATE"))))

    def test_nonpixel_trailing_zlib_payload_rejected(self):
        target = self.raw / self.method / "file-0.png"
        def change():
            header = struct.pack(">IIBBBBB", 1, 1, 8, 2, 0, 0, 0)
            target.write_bytes(capture.PNG + chunk(b"IHDR", header) +
                               chunk(b"IDAT", zlib.compress(b"\0\0\0\0") + b"PRIVATE") + chunk(b"IEND", b""))
        self.rejected(change)

    def test_total_size_fence(self):
        previous = capture.MAX_TOTAL
        self.addCleanup(setattr, capture, "MAX_TOTAL", previous)
        capture.MAX_TOTAL = 1
        self.rejected(lambda: None)


if __name__ == "__main__":
    unittest.main()
