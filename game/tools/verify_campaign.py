"""Run Godot audits from publishable project files with disposable save profiles."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

GAME = Path(__file__).resolve().parents[1]
SUITES = {
    "flow": ("CampaignLifecycle", "CampaignRoute", "MapGateFlow", "TrailStation", "FieldFolio", "Homecoming",
             "RidgeJourney", "PassExtension", "CourseRun"),
    "animation": ("VisualAudio", "EnemyState", "RiderRecovery", "LatePatrol",
                  "RegionalRoster", "AlpineDuel", "FoundryCombat", "Workshop", "MotionContinuity"),
}


def profile_root():
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support"
    if os.name == "nt":
        return Path(os.environ["APPDATA"])
    return Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")


def run(game, engine, args, label, marker=None):
    parent = profile_root()
    parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="Skiknight-Campaign-QA-", dir=parent) as profile:
        (game / "override.cfg").write_text(
            '[application]\nconfig/use_custom_user_dir=true\n'
            f'config/custom_user_dir_name="{Path(profile).name}"\n',
            encoding="utf-8",
        )
        result = subprocess.run([engine, "--headless", "--path", str(game), *args],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, errors="replace", timeout=600)
    issues = re.search(r"(?m)^(?:SCRIPT ERROR|ERROR|WARNING):", result.stdout)
    ok = result.returncode == 0 and not issues and (not marker or marker in result.stdout)
    print(f"{'PASS' if ok else 'FAIL'}  {label}", flush=True)
    if not ok:
        print(result.stdout[-6000:] if not issues else result.stdout[issues.start():][:6000])
    return ok


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", choices=["all", *SUITES], default="all")
    parser.add_argument("--godot", default="godot")
    options = parser.parse_args()
    # No untracked source sheets, local .godot cache, or player profile can mask a missing asset.
    files = subprocess.check_output(["git", "ls-files", "-z", "--", "."], cwd=GAME)
    with tempfile.TemporaryDirectory(prefix="skiknight-build-") as build:
        game = Path(build)
        for name in filter(None, files.split(b"\0")):
            path = Path(os.fsdecode(name))
            if (GAME / path).is_file():
                (game / path).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(GAME / path, game / path)
        if not run(game, options.godot, ["--editor", "--import"], "clean asset import"):
            return 1
        tests = (sorted((game / "tests").glob("*Audit.tscn")) if options.suite == "all"
                 else [game / "tests" / (n + "Audit.tscn") for n in SUITES[options.suite]])
        if not tests:
            return 1
        cases = [(test.stem, ["res://tests/" + test.name]) for test in tests]
        if any(test.stem == "HomecomingAudit" for test in tests):
            cases.append(("HomecomingAudit (keyboard, rematches)",
                          ["res://tests/HomecomingAudit.tscn", "--", "keyboard", "retry"]))
        if any(test.stem == "CourseRunAudit" for test in tests):
            cases.append(("CourseRunAudit (keyboard)",
                          ["res://tests/CourseRunAudit.tscn", "--", "keyboard"]))
        passed = sum(run(game, options.godot, ["--fixed-fps", "60", "--quit-after", "42000", *args],
                         label, "AUDIT_OK") for label, args in cases)
        print(f"{passed}/{len(cases)} audits passed")
        return int(passed != len(cases))


if __name__ == "__main__":
    sys.exit(main())
