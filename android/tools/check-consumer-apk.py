"""Validate the actual unsigned APK's packaged native closure, not device execution."""
import importlib.util
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile
import zipfile

PIN = "4e5ae011275da2b02eecf4e22c4875e299e4bfde"
ABIS = {"arm64-v8a": "aarch64", "x86_64": "x86_64"}
LIBRARY = re.compile(r"lib/(arm64-v8a|x86_64)/(lib[A-Za-z0-9_.+-]+\.so)\Z")
V1_SIGNATURE = re.compile(r"META-INF/(?:[^/]+\.(?:SF|RSA|DSA|EC)|SIG-[^/]+)\Z", re.I)


def expect(condition, message):
    if not condition:
        raise ValueError(message)


def validate(engine, apk, staged, ndk):
    commit = subprocess.check_output(["git", "-C", str(engine), "rev-parse", "HEAD"], text=True).strip()
    expect(commit == PIN, "Wrong neutral engine revision")
    expect((staged / "revision.txt").read_text().strip() == PIN, "Wrong prepared engine revision")
    spec = importlib.util.spec_from_file_location("engine_elf_audit", engine / "tools/check_android_elf.py")
    module = importlib.util.module_from_spec(spec)
    sys.dont_write_bytecode = True
    spec.loader.exec_module(module)
    llvm = ndk / "toolchains/llvm/prebuilt/linux-x86_64"
    readelf = llvm / "bin/llvm-readelf"
    nm = llvm / "bin/llvm-nm"
    with zipfile.ZipFile(apk) as archive, tempfile.TemporaryDirectory(prefix="puzzall-unsigned-apk-") as temp:
        infos = archive.infolist()
        names = [i.filename for i in infos]
        expect(len(set(names)) == len(names), "Duplicate APK entries")
        expect("AndroidManifest.xml" in names and "classes.dex" in names, "Missing app manifest or bytecode")
        expect(not any(V1_SIGNATURE.fullmatch(n) for n in names), "Unexpected v1 signatures")
        # APK signing block magic ends immediately before the central directory.
        # No signing block is expected in this deliberately unsigned proof.
        with apk.open("rb") as source:
            expect(archive.start_dir >= 16, "Invalid ZIP central directory")
            source.seek(archive.start_dir - 16)
            expect(source.read(16) != b"APK Sig Block 42", "Unexpected APK signing block")
        local = Path(temp)
        expected = {f"lib/{abi}/{p.name}" for abi in ABIS
                    for p in (staged / "jniLibs" / abi).iterdir() if p.is_file()}
        actual = {n for n in names if n.startswith("lib/") and not n.endswith("/")}
        expect(actual == expected, f"Packaged native names differ: missing={sorted(expected-actual)}, extra={sorted(actual-expected)}")
        for info in infos:
            if info.filename not in actual:
                continue
            match = LIBRARY.fullmatch(info.filename)
            expect(match is not None, f"Unexpected packaged library path: {info.filename}")
            expect(info.compress_type == zipfile.ZIP_STORED, f"Compressed native library: {info.filename}")
            target = local.joinpath(*PurePosixPath(info.filename).parts)
            target.parent.mkdir(parents=True, exist_ok=True)
            # AGP may strip debug symbols; audit the bytes actually packaged.
            with archive.open(info) as source, target.open("wb") as dest:
                shutil.copyfileobj(source, dest)
        for abi, arch in ABIS.items():
            runtime = local / "lib" / abi
            roots = list(runtime.iterdir())
            platform = llvm / f"sysroot/usr/lib/{arch}-linux-android/26"
            bundled, _ = module.audit(readelf, abi, roots, [runtime], platform)
            expect(set(bundled) == {p.name for p in roots}, f"Incomplete packaged closure for {abi}")
            expect("libPuzzleMechanicsC.so" in module.inspect_elf(readelf, runtime / "libpuzzle_mechanics_jni.so", abi),
                   f"{abi} JNI bridge is not linked to the neutral C ABI")
            for name, symbols in {
                "libPuzzleMechanicsC.so": ["puzzle_wire_v1_handle", "practice_wire_v1_handle", "practice_wire_v2_handle", "practice_check_v1_handle"],
                "libpuzzle_mechanics_jni.so": [
                    "Java_com_mohanpednekar_puzzlemechanics_PuzzleMechanicsNative_handle",
                    "Java_com_mohanpednekar_puzzlemechanics_PuzzleMechanicsNative_handlePractice",
                    "Java_com_mohanpednekar_puzzlemechanics_PuzzleMechanicsNative_handlePracticeV2",
                    "Java_com_mohanpednekar_puzzlemechanics_PuzzleMechanicsNative_handlePracticeCheckV1",
                ],
            }.items():
                output = subprocess.check_output([str(nm), "-D", "--defined-only", str(runtime / name)], text=True)
                for symbol in symbols:
                    expect(any(line.split()[-1:] == [symbol] for line in output.splitlines()),
                           f"Missing {abi} exported symbol: {symbol}")
            total = sum(p.stat().st_size for p in roots)
            print(f"{abi}: {len(bundled)} actual packaged ELF objects, {total} bytes, closure and exports verified")
        print(f"Unsigned APK: {apk.stat().st_size} bytes; static packaging proof only")


if __name__ == "__main__":
    if len(sys.argv) != 5:
        raise SystemExit("check-consumer-apk.py ENGINE APK STAGED NDK")
    validate(*(Path(value).resolve(strict=True) for value in sys.argv[1:]))
