"""Stage exact audited native closure and neutral Java binding, not a release."""
import hashlib
import importlib.util
from pathlib import Path
import shutil
import subprocess
import sys

PIN = "51b79cafcd059b3a8bd6191dfc5633a29f2d6e63"
SDK = "swift-6.4.4-RELEASE_android.artifactbundle"

def run(*args):
    return subprocess.check_output(args, text=True).strip()

def stage(engine, scratch, ndk, out):
    if run("git", "-C", str(engine), "rev-parse", "HEAD") != PIN:
        raise ValueError("Wrong PuzzleCore commit")
    if run("git", "-C", str(engine), "status", "--porcelain", "--untracked-files=all"):
        raise ValueError("PuzzleCore checkout is not clean")
    # Use the reviewed upstream dependency/SONAME/16KiB audit, not a new resolver.
    spec = importlib.util.spec_from_file_location("engine_elf_audit", engine / "tools/check_android_elf.py")
    module = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(module)
    llvm = ndk / "toolchains/llvm/prebuilt/linux-x86_64"
    readelf = llvm / "bin/llvm-readelf"
    sdk = scratch / "swift-sdks" / SDK / "swift-android/swift-resources/usr/lib"
    paths = []
    for abi, arch in [("arm64-v8a", "aarch64"), ("x86_64", "x86_64")]:
        runtime = sdk / f"swift-{arch}/android"
        ndk_lib = llvm / f"sysroot/usr/lib/{arch}-linux-android"
        product = scratch / f"build/{abi}/out/Products/Release-android-{arch}/libPuzzleMechanicsC.so"
        bridge = scratch / f"probe/{abi}/libpuzzle_mechanics_jni.so"
        bundled, _ = module.audit(readelf, abi, [product, bridge], [runtime, ndk_lib], ndk_lib / "26")
        target = out / "jniLibs" / abi
        target.mkdir(parents=True)
        for name, file in bundled.items():
            if not name.endswith(".so"):
                raise ValueError(f"APK native package cannot accept library name {name}")
            dest = target / name
            shutil.copyfile(file, dest)
            paths.append(dest)
        # Re-audit the actual packaged copies with the closed dependency directory.
        verified, _ = module.audit(readelf, abi, list(target.iterdir()), [target], ndk_lib / "26")
        if set(verified) != set(bundled):
            raise ValueError("Staged dependency closure differs")
        print(f"{abi}: {len(verified)} native shared objects, static closure verified")
    binding_path = Path("com/mohanpednekar/puzzlemechanics/PuzzleMechanicsNative.java")
    binding = out / "java" / binding_path
    binding.parent.mkdir(parents=True)
    shutil.copyfile(engine / "interop/jni/java" / binding_path, binding)
    paths.append(binding)
    (out / "revision.txt").write_text(PIN + "\n")
    (out / "sha256.txt").write_text("".join(
        f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(out).as_posix()}\n"
        for p in sorted(paths)
    ))

if __name__ == "__main__":
    if len(sys.argv) != 5:
        raise SystemExit("stage-engine.py ENGINE SCRATCH NDK OUTPUT")
    stage(*(Path(p).resolve(strict=True) for p in sys.argv[1:]))
