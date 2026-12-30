import json
import os
from pathlib import Path
import plistlib
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
import unittest


REPO_ROOT = Path(__file__).resolve().parents[1]
PACKAGE_SCRIPT = REPO_ROOT / "scripts/package-app.sh"
NOTARIZE_SCRIPT = REPO_ROOT / "scripts/notarize-dmg.sh"
RELEASE_LOCAL_SCRIPT = REPO_ROOT / "scripts/release-local.sh"
MACOS_RELEASE_WORKFLOW = REPO_ROOT / ".github/workflows/macos-release.yml"


def _write_executable(path: Path, content: str) -> None:
    path.write_text(content)
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


BLOCKING_TOOL = 'echo "$$" >> "$STARTED"\nexec sleep 30'


def _assert_cancellation(test, command, env, root, sig):
    # Signal only the parent. The script must reap the entire group,
    # including a tool running inside each notarization subshell.
    scratch = root / "scratch"
    scratch.mkdir()
    log = root / "started"
    env.update(TMPDIR=str(scratch), STARTED=str(log))
    process = subprocess.Popen(command, env=env, start_new_session=True)
    try:
        deadline = time.monotonic() + 5
        while not log.exists() or len(log.read_text().splitlines()) < 2:
            test.assertIsNone(process.poll(), "script exited before both tools started")
            test.assertLess(time.monotonic(), deadline, "tools did not start")
            time.sleep(0.02)
        process.send_signal(sig)
        test.assertEqual(process.wait(timeout=5), 128 + sig)
        test.assertEqual(list(scratch.iterdir()), [])
        with test.assertRaises(ProcessLookupError):
            os.killpg(process.pid, 0)
    finally:
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        process.wait()


@unittest.skipUnless(shutil.which("zsh"), "notarize-dmg.sh requires zsh")
class NotarizeDmgScriptTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.bin_dir = self.root / "bin"
        self.bin_dir.mkdir()
        self.log_file = self.root / "calls.log"

    def _make_stub_tools(self, xcrun_body: str, spctl_body: str = "exit 0") -> dict[str, str]:
        _write_executable(self.bin_dir / "xcrun", f"#!/bin/sh\n{xcrun_body}\n")
        _write_executable(self.bin_dir / "spctl", f"#!/bin/sh\n{spctl_body}\n")
        env = dict(os.environ)
        env["PATH"] = f"{self.bin_dir}:{env.get('PATH', '')}"
        env["CALL_LOG"] = str(self.log_file)
        env["FANBAR_NOTARY_PROFILE"] = "test-profile"
        env["FANBAR_STAPLE_RETRY_DELAY"] = "0"
        return env

    def test_single_dmg_notarizes_staples_validates_and_assesses(self):
        dmg = self.root / "FanBar-1.0.dmg"
        dmg.write_bytes(b"dmg")
        env = self._make_stub_tools(
            'echo "xcrun $*" >> "$CALL_LOG"\nexit 0',
            'echo "spctl $*" >> "$CALL_LOG"\nexit 0',
        )
        result = subprocess.run(
            ["zsh", str(NOTARIZE_SCRIPT), str(dmg)],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        calls = self.log_file.read_text().splitlines()
        self.assertEqual(len(calls), 4)
        self.assertIn(f"xcrun notarytool submit {dmg} --keychain-profile test-profile --wait", calls[0])
        self.assertEqual(calls[1], f"xcrun stapler staple {dmg}")
        self.assertEqual(calls[2], f"xcrun stapler validate {dmg}")
        self.assertIn(f"spctl --assess --type open --context context:primary-signature --verbose=2 {dmg}", calls[3])

    def test_multiple_dmgs_notarize_concurrently(self):
        dmgs = [self.root / f"FanBar-1.0-{suffix}.dmg" for suffix in ("universal", "arm64", "x86_64")]
        for dmg in dmgs:
            dmg.write_bytes(b"dmg")
        barrier_dir = self.root / "barrier"
        barrier_dir.mkdir()
        # Deterministic concurrency proof: each notarytool worker creates a marker
        # and waits until all 3 markers exist simultaneously. A serial loop would
        # time out and exit 1.
        xcrun_body = f"""
if [ "$1" = "notarytool" ]; then
    dmg="$3"
    touch "{barrier_dir}/$(basename "$dmg")"
    attempts=0
    while [ "$(ls -1 "{barrier_dir}" | wc -l | tr -d ' ')" -lt 3 ]; do
        attempts=$((attempts + 1))
        if [ "$attempts" -ge 50 ]; then
            echo "notarization did not run concurrently" >&2
            exit 1
        fi
        sleep 0.05
    done
fi
echo "xcrun $*" >> "$CALL_LOG"
exit 0
"""
        env = self._make_stub_tools(xcrun_body, 'echo "spctl $*" >> "$CALL_LOG"\nexit 0')
        result = subprocess.run(
            ["zsh", str(NOTARIZE_SCRIPT), *(str(d) for d in dmgs)],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        for dmg in dmgs:
            self.assertIn(f"=== Notarize {dmg.name} ===", result.stdout)
            self.assertIn(f"Notarized {dmg}", result.stdout)

    def test_termination_stops_active_notary_tools_and_removes_logs(self):
        dmgs = [self.root / name for name in ("one.dmg", "two.dmg")]
        for dmg in dmgs:
            dmg.touch()
        _assert_cancellation(
            self, ["zsh", NOTARIZE_SCRIPT, *dmgs], self._make_stub_tools(BLOCKING_TOOL), self.root, signal.SIGTERM
        )

    def test_multiple_dmgs_fail_when_any_submission_fails(self):
        dmgs = [self.root / f"FanBar-1.0-{suffix}.dmg" for suffix in ("universal", "arm64", "x86_64")]
        for dmg in dmgs:
            dmg.write_bytes(b"dmg")
        xcrun_body = """
if [ "$1" = "notarytool" ] && [ "$(basename "$3")" = "FanBar-1.0-arm64.dmg" ]; then
    echo "simulated notary error" >&2
    exit 1
fi
exit 0
"""
        env = self._make_stub_tools(xcrun_body)
        result = subprocess.run(
            ["zsh", str(NOTARIZE_SCRIPT), *(str(d) for d in dmgs)],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("simulated notary error", result.stdout)
        self.assertIn("FanBar-1.0-arm64.dmg", result.stderr)

    def test_missing_dmg_fails_before_submitting_any_dmg(self):
        existing = self.root / "FanBar-1.0.dmg"
        existing.write_bytes(b"dmg")
        missing = self.root / "FanBar-1.0-missing.dmg"
        env = self._make_stub_tools('echo "xcrun $*" >> "$CALL_LOG"\nexit 0')
        result = subprocess.run(
            ["zsh", str(NOTARIZE_SCRIPT), str(existing), str(missing)],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.log_file.exists())

    def test_staple_retries_transient_failures_then_succeeds(self):
        dmg = self.root / "FanBar-1.0.dmg"
        dmg.write_bytes(b"dmg")
        counter = self.root / "staple-count"
        xcrun_body = f"""
if [ "$1" = "stapler" ] && [ "$2" = "staple" ]; then
    count=0
    if [ -f "{counter}" ]; then count="$(cat "{counter}")"; fi
    count=$((count + 1))
    echo "$count" > "{counter}"
    if [ "$count" -lt 3 ]; then
        echo "transient CloudKit error" >&2
        exit 68
    fi
fi
exit 0
"""
        env = self._make_stub_tools(xcrun_body)
        result = subprocess.run(
            ["zsh", str(NOTARIZE_SCRIPT), str(dmg)],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertEqual(counter.read_text().strip(), "3")


@unittest.skipUnless(sys.platform == "darwin", "package-app.sh thinning requires macOS lipo/codesign/vtool")
class PackageAppThinningTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.min_os = plistlib.loads((REPO_ROOT / "App/Info.plist").read_bytes())["LSMinimumSystemVersion"]

    def _compile_universal_binary(
        self,
        dest: Path,
        *,
        archs: tuple[str, ...] = ("arm64", "x86_64"),
        minos: str | None = None,
        extra_string: str = "",
        dylib: bool = False,
    ) -> None:
        minos = minos or self.min_os
        dest.parent.mkdir(parents=True, exist_ok=True)
        src = self.root / f"{dest.name}_{id(dest)}.c"
        if dylib:
            src.write_text(f'const char *fanbar_stub(void) {{ return "{extra_string}"; }}\n')
        else:
            src.write_text(
                f'const char *marker = "{extra_string}";\n'
                "int main(void) { return marker[0] == 1; }\n"
            )
        slices = []
        for arch in archs:
            out = self.root / f"{dest.name}_{arch}_{id(dest)}"
            cmd = ["clang", "-arch", arch, f"-mmacosx-version-min={minos}"]
            if dylib:
                cmd += ["-dynamiclib", "-install_name", f"@rpath/{dest.name}"]
            cmd += [str(src), "-o", str(out)]
            subprocess.run(cmd, check=True)
            slices.append(str(out))
        if len(slices) == 1:
            shutil.copy2(slices[0], dest)
        else:
            subprocess.run(["lipo", "-create", *slices, "-output", str(dest)], check=True)

    def _make_stub_bundle(self, bundle_path: Path, bundle_id: str, executable_name: str, *, dylib: bool = False) -> None:
        contents = bundle_path / "Contents"
        macos = contents / "MacOS"
        macos.mkdir(parents=True, exist_ok=True)
        (contents / "Info.plist").write_bytes(
            plistlib.dumps(
                {
                    "CFBundleIdentifier": bundle_id,
                    "CFBundleExecutable": executable_name,
                    "CFBundlePackageType": "APPL",
                    "CFBundleShortVersionString": "1.0",
                    "CFBundleVersion": "1",
                }
            )
        )
        self._compile_universal_binary(macos / executable_name, dylib=dylib)

    def _build_fixture_universal_app(
        self,
        *,
        name: str = "UniversalFanBar.app",
        archs: tuple[str, ...] = ("arm64", "x86_64"),
        minos: str | None = None,
        fanbar_extra_string: str = "",
    ) -> Path:
        app = self.root / name
        contents = app / "Contents"
        (contents / "MacOS").mkdir(parents=True)
        (contents / "Helpers").mkdir(parents=True)
        (contents / "Library/LaunchServices").mkdir(parents=True)
        (contents / "Library/LaunchDaemons").mkdir(parents=True)
        (contents / "Resources").mkdir(parents=True)

        shutil.copy(REPO_ROOT / "App/Info.plist", contents / "Info.plist")

        self._compile_universal_binary(
            contents / "MacOS/FanBar", archs=archs, minos=minos, extra_string=fanbar_extra_string
        )
        self._compile_universal_binary(contents / "MacOS/FanBarDiagnostics", archs=archs, minos=minos)
        self._compile_universal_binary(contents / "Helpers/fanbar", archs=archs, minos=minos)
        self._compile_universal_binary(
            contents / "Library/LaunchServices/local.fanbar.helper", archs=archs, minos=minos
        )

        # Widget appex
        widget = contents / "PlugIns/FanBarWidget.appex"
        (widget / "Contents/MacOS").mkdir(parents=True)
        (widget / "Contents/Info.plist").write_bytes(
            plistlib.dumps(
                {
                    "CFBundleIdentifier": "local.fanbar.app.widget",
                    "CFBundleExecutable": "FanBarWidget",
                    "CFBundlePackageType": "XPC!",
                    "CFBundleShortVersionString": "0.0.1",
                    "CFBundleVersion": "1",
                }
            )
        )
        self._compile_universal_binary(widget / "Contents/MacOS/FanBarWidget", archs=archs, minos="14.0")

        # Embedded concurrency runtime
        self._compile_universal_binary(
            contents / "Frameworks/libswift_Concurrency.dylib", archs=archs, minos=minos, dylib=True
        )

        # Minimal Sparkle.framework structure matching package-app.sh's signing layout.
        sparkle = contents / "Frameworks/Sparkle.framework"
        version_b = sparkle / "Versions/B"
        (version_b / "Resources").mkdir(parents=True)
        (version_b / "Resources/Info.plist").write_bytes(
            plistlib.dumps(
                {
                    "CFBundleIdentifier": "org.sparkle-project.Sparkle",
                    "CFBundleExecutable": "Sparkle",
                    "CFBundlePackageType": "FMWK",
                    "CFBundleShortVersionString": "2.0",
                    "CFBundleVersion": "2000",
                }
            )
        )
        self._compile_universal_binary(version_b / "Sparkle", dylib=True)
        self._compile_universal_binary(version_b / "Autoupdate")
        self._make_stub_bundle(version_b / "Updater.app", "org.sparkle-project.Sparkle.Updater", "Updater")
        self._make_stub_bundle(
            version_b / "XPCServices/Downloader.xpc", "org.sparkle-project.Downloader", "Downloader"
        )
        self._make_stub_bundle(
            version_b / "XPCServices/Installer.xpc", "org.sparkle-project.Installer", "Installer"
        )
        os.symlink("B", sparkle / "Versions/Current")
        os.symlink("Versions/Current/Sparkle", sparkle / "Sparkle")
        os.symlink("Versions/Current/Resources", sparkle / "Resources")

        # Sign the universal fixture so thinning exercises real signature replacement.
        for target in (
            version_b / "XPCServices/Downloader.xpc",
            version_b / "XPCServices/Installer.xpc",
            version_b / "Updater.app",
            version_b / "Autoupdate",
            sparkle,
            contents / "Frameworks/libswift_Concurrency.dylib",
            contents / "MacOS/FanBarDiagnostics",
            contents / "Helpers/fanbar",
            contents / "Library/LaunchServices/local.fanbar.helper",
            widget,
            app,
        ):
            subprocess.run(["codesign", "--force", "--sign", "-", str(target)], check=True, capture_output=True)
        return app

    def _thin_env(self, source_app: Path, archs: str, output_app: Path) -> dict[str, str]:
        # Put failing swift/xcodebuild stubs first on PATH to prove thinning never compiles.
        stub_bin = self.root / "fail-compilers"
        stub_bin.mkdir(exist_ok=True)
        for tool in ("swift", "xcodebuild"):
            _write_executable(
                stub_bin / tool,
                f'#!/bin/sh\necho "{tool} must not be invoked during FANBAR_THIN_FROM_APP" >&2\nexit 99\n',
            )
        env = dict(os.environ)
        env["PATH"] = f"{stub_bin}:{env.get('PATH', '')}"
        env["FANBAR_THIN_FROM_APP"] = str(source_app)
        env["FANBAR_ARCHS"] = archs
        env["FANBAR_APP_OUTPUT"] = str(output_app)
        env["FANBAR_SIGN_IDENTITY"] = "-"
        env["FANBAR_ALLOW_ADHOC"] = "1"
        return env

    def test_thins_universal_bundle_to_arm64_and_x86_64_without_rebuilding(self):
        universal_app = self._build_fixture_universal_app()
        app_plist = plistlib.loads((REPO_ROOT / "App/Info.plist").read_bytes())

        for target_arch in ("arm64", "x86_64"):
            with self.subTest(arch=target_arch):
                output_app = self.root / f"FanBar-{target_arch}.app"
                result = subprocess.run(
                    ["zsh", str(PACKAGE_SCRIPT)],
                    env=self._thin_env(universal_app, target_arch, output_app),
                    capture_output=True,
                    text=True,
                    check=False,
                )
                self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
                subprocess.run(
                    ["codesign", "--verify", "--deep", "--strict", "--verbose=2", str(output_app)],
                    check=True,
                    capture_output=True,
                )
                for relative in (
                    "Contents/MacOS/FanBar",
                    "Contents/MacOS/FanBarDiagnostics",
                    "Contents/Helpers/fanbar",
                    "Contents/Library/LaunchServices/local.fanbar.helper",
                    "Contents/PlugIns/FanBarWidget.appex/Contents/MacOS/FanBarWidget",
                    "Contents/Frameworks/libswift_Concurrency.dylib",
                ):
                    archs = subprocess.check_output(
                        ["lipo", "-archs", str(output_app / relative)], text=True
                    ).strip()
                    self.assertEqual(archs, target_arch, relative)

                widget_plist = plistlib.loads(
                    (output_app / "Contents/PlugIns/FanBarWidget.appex/Contents/Info.plist").read_bytes()
                )
                self.assertEqual(widget_plist["CFBundleShortVersionString"], app_plist["CFBundleShortVersionString"])
                self.assertEqual(widget_plist["CFBundleVersion"], app_plist["CFBundleVersion"])

    def test_thin_rejects_multiple_or_empty_architectures(self):
        universal_app = self._build_fixture_universal_app()
        for bad_archs in ("", "arm64 x86_64"):
            with self.subTest(archs=bad_archs):
                output_app = self.root / "Bad.app"
                result = subprocess.run(
                    ["zsh", str(PACKAGE_SCRIPT)],
                    env=self._thin_env(universal_app, bad_archs, output_app),
                    capture_output=True,
                    text=True,
                    check=False,
                )
                self.assertEqual(result.returncode, 2)
                self.assertFalse(output_app.exists())

    def test_thin_cannot_replace_default_universal_app_when_output_is_unset(self):
        # Keep the default dist path isolated from any existing build.
        script = self.root / "scripts/package-app.sh"
        script.parent.mkdir()
        shutil.copy(PACKAGE_SCRIPT, script)
        (self.root / "App").mkdir()
        shutil.copy(REPO_ROOT / "App/Info.plist", self.root / "App")
        source = self.root / "dist/FanBar.app"
        source.mkdir(parents=True)
        env = self._thin_env(Path("dist/FanBar.app"), "arm64", source)
        del env["FANBAR_APP_OUTPUT"]
        result = subprocess.run(["zsh", script], env=env, capture_output=True, text=True)
        self.assertEqual(result.returncode, 2, result.stderr)
        self.assertIn("FANBAR_APP_OUTPUT", result.stderr)

    def test_thin_rejects_output_aliasing_the_source_before_copying(self):
        source = self.root / "dist/Universal.app"
        source.mkdir(parents=True)
        nested = self.root / "dist/build"
        nested.mkdir()
        alias = self.root / "alias"
        alias.symlink_to(nested, target_is_directory=True)
        # Resolve the symlink before "..", including when a missing component
        # prevents a direct file identity comparison until mkdir -p runs.
        cases = [
            (source, source),
            (source, source / "Thin.app"),
            (source, source.parent),
            (source, alias / "../Universal.app"),
            (source, alias / "../new/../Universal.app"),
            (alias / "../Universal.app", source.parent),
        ]
        for input_app, output in cases:
            with self.subTest(source=input_app, output=output):
                result = subprocess.run(
                    ["zsh", PACKAGE_SCRIPT], env=self._thin_env(input_app, "arm64", output),
                    capture_output=True, text=True,
                )
                self.assertEqual(result.returncode, 2, result.stderr)
                self.assertIn("FANBAR_APP_OUTPUT", result.stderr)
                self.assertTrue(source.is_dir())

    def test_thin_rejects_missing_requested_slice(self):
        arm_only_app = self._build_fixture_universal_app(archs=("arm64",))
        output_app = self.root / "MissingSlice.app"
        result = subprocess.run(
            ["zsh", str(PACKAGE_SCRIPT)],
            env=self._thin_env(arm_only_app, "x86_64", output_app),
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("does not contain a x86_64 slice", result.stderr)
        self.assertFalse(output_app.exists())

    def test_thin_still_enforces_deployment_target_and_bundle_module_checks(self):
        wrong_minos_app = self._build_fixture_universal_app(minos="12.0")
        output_app = self.root / "WrongMinOS.app"
        result = subprocess.run(
            ["zsh", str(PACKAGE_SCRIPT)],
            env=self._thin_env(wrong_minos_app, "arm64", output_app),
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("LSMinimumSystemVersion", result.stderr)

        trapping_app = self._build_fixture_universal_app(
            name="TrappingUniversalFanBar.app",
            fanbar_extra_string="could not load resource bundle",
        )
        output_app = self.root / "TrappingBundle.app"
        env = self._thin_env(trapping_app, "arm64", output_app)
        # More than a pipe buffer after the early match: grep -q would
        # give strings SIGPIPE and mask the match under pipefail.
        strings = self.root / "fail-compilers/strings"
        _write_executable(strings, """#!/bin/sh
/usr/bin/strings "$@"
exec awk 'BEGIN { for (i=0; i<100000; i++) print "padding" }'
""")
        result = subprocess.run(
            ["zsh", str(PACKAGE_SCRIPT)],
            env=env,
            capture_output=True,
            text=True,
            check=False,
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Bundle.module", result.stderr)

        _write_executable(strings, "#!/bin/sh\nexit 9\n")
        result = subprocess.run(["zsh", PACKAGE_SCRIPT], env=env, capture_output=True, text=True)
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(output_app.exists())

    def _build_env(self, stub_bin):
        env = dict(os.environ)
        env.pop("FANBAR_THIN_FROM_APP", None)
        env["PATH"] = f"{stub_bin}:{env.get('PATH', '')}"
        env["FANBAR_ARCHS"] = "x86_64 arm64"
        env["FANBAR_SIGN_IDENTITY"] = "-"
        env["FANBAR_ALLOW_ADHOC"] = "1"
        return env

    def test_interrupt_stops_both_compilers_and_removes_temporary_bundle(self):
        stub_bin = self.root / "compilers"
        stub_bin.mkdir()
        for compiler in ("swift", "xcodebuild"):
            _write_executable(stub_bin / compiler, "#!/bin/sh\n" + BLOCKING_TOOL)
        _assert_cancellation(self, ["zsh", PACKAGE_SCRIPT], self._build_env(stub_bin), self.root, signal.SIGINT)

    def test_full_build_runs_swift_and_xcodebuild_concurrently_and_cancels_widget_on_swift_failure(self):
        stub_bin = self.root / "stub-compilers"
        stub_bin.mkdir()
        barrier_dir = self.root / "build-barrier"
        barrier_dir.mkdir()
        derived_data_log = self.root / "xcodebuild-args.log"
        _write_executable(
            stub_bin / "xcodebuild",
            f"""#!/bin/sh
echo "$*" > "{derived_data_log}"
touch "{barrier_dir}/xcodebuild"
exec sleep 30
""",
        )
        _write_executable(
            stub_bin / "swift",
            f"""#!/bin/sh
touch "{barrier_dir}/swift"
attempts=0
while [ ! -f "{barrier_dir}/xcodebuild" ]; do
    attempts=$((attempts + 1))
    if [ "$attempts" -ge 50 ]; then
        echo "xcodebuild did not start concurrently with swift build" >&2
        exit 2
    fi
    sleep 0.05
done
echo "simulated swift compile error" >&2
exit 42
""",
        )
        env = self._build_env(stub_bin)
        result = subprocess.run(
            ["zsh", str(PACKAGE_SCRIPT)],
            env=env,
            capture_output=True,
            text=True,
            timeout=10,
            check=False,
        )
        self.assertEqual(result.returncode, 42, result.stderr + result.stdout)
        self.assertIn("simulated swift compile error", result.stderr)
        self.assertIn(".build/widget-xcode/arm64-x86_64", derived_data_log.read_text())


class ReleasePackagingWiringTests(unittest.TestCase):
    def test_release_local_thins_single_arch_bundles_and_parallelizes_notarization(self):
        script = RELEASE_LOCAL_SCRIPT.read_text()
        self.assertLess(
            script.index("unset FANBAR_THIN_FROM_APP FANBAR_EXPECTED_ARCHS"), script.index("zsh scripts/package-app.sh")
        )
        self.assertEqual(script.count('FANBAR_THIN_FROM_APP="${universal_app}"'), 2)
        self.assertIn('zsh scripts/notarize-dmg.sh "${dmg_path}" "${arm64_dmg}" "${x86_dmg}"', script)

    def test_macos_release_workflow_thins_and_parallelizes_notarization(self):
        raw = subprocess.check_output(
            ["ruby", "-ryaml", "-rjson", "-e", "puts JSON.generate(YAML.load_file(ARGV[0]))", str(MACOS_RELEASE_WORKFLOW)],
            text=True,
        )
        jobs = json.loads(raw)["jobs"]
        build_steps = {step["name"]: step for step in jobs["build"]["steps"]}
        self.assertIn("Test packaging scripts", build_steps)
        self.assertIn("Verify thinned single-arch bundles", build_steps)

        release_steps = {step["name"]: step for step in jobs["release"]["steps"]}
        self.assertEqual(
            release_steps["Build Developer ID app and DMG (arm64)"]["env"]["FANBAR_THIN_FROM_APP"],
            "dist/FanBar.app",
        )
        self.assertEqual(
            release_steps["Build Developer ID app and DMG (x86_64)"]["env"]["FANBAR_THIN_FROM_APP"],
            "dist/FanBar.app",
        )
        notarize_run = release_steps["Notarize and staple"]["run"]
        self.assertIn('zsh scripts/notarize-dmg.sh "${dmgs[@]}"', notarize_run)
        self.assertNotIn("for dmg_path", notarize_run)


if __name__ == "__main__":
    unittest.main()
