# Windowed practice platform compile probe

The full internal XcodeGen project includes separate Mac and VisionOS local practice targets. The existing signed TestFlight workflow still builds the phone, Watch companion and optional TV target only. Its signed product and receipt behavior must not be changed by this probe. The two windowed targets use the shared WindowedPractice template with PRODUCT_NAME=Puzzall.

This source-only script is not connected to any workflow. Future use requires separately reviewed admission inside an existing centrally granted post-merge Mac job, after normal primary work, with a disposable exact-source checkout and an external empty output directory. No separate Mac job, PR Mac check, direct dispatch, cancellation or live credentials are authorized. The runner needs XcodeGen and Xcode 27 with the selected SDK already installed.

| Platform | Scheme | SDK | Expected unsigned executable |
|---|---|---|---|
| macos | PuzzallMac | macosx 27 | Release/Puzzall.app/Contents/MacOS/Puzzall |
| visionos | PuzzallVision | xrsimulator 27 | Release-xrsimulator/Puzzall.app/Puzzall |

```sh
# Example only in a separately approved existing admitted job:
mkdir -p "$RUNNER_TEMP/puzzall-macos-compile"
bash tools/validate-platform-pilot.sh macos "$ADMITTED_SHA" "$RUNNER_TEMP/puzzall-macos-compile"
```

The script checks the immutable SHA and a disposable checkout, rejects stale generated project/plists and output symlinks, selects the explicit platform SDK and destination, requires a fresh nonempty result bundle/log and exact Mach-O application executable, and performs only an unsigned build. Failures must remain separate from successful iOS/TV/Watch upload receipts. Linux tests use mock tools and artifacts, not Apple SDK execution or device proof. Mac/Vision native compilation, focus/gaze, Apple platform records, signing profiles, archive/export, upload, and exact internal group receipts are still unverified; any such distribution change needs its own review and approval.
