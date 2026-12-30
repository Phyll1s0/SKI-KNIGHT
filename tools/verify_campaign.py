"""Run Godot audits from publishable project files with disposable save profiles."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile

GAME = Path(__file__).resolve().parents[1]
SWITCHBACKS = ("PrintSlope", "Outcrop", "Afterlight", "AfterlightAlbum", "PrintCircuit",
               "MoonFan", "IceRead", "WindSurvey", "PrintMap", "ParcelMap", "PlateRibbon", "VillageEchoes", "Pairing")
SWITCHBACK_PADS = ("AfterlightAudit", "PrintCircuitAudit", "MoonFanAudit", "IceReadAudit")
SWITCHBACK_RATES = (*SWITCHBACK_PADS, "PrintSlopeAudit", "AfterlightAlbumAudit", "PrintMapAudit",
                    "PlateRibbonAudit", *(f"{name} (controller)" for name in SWITCHBACK_PADS))
SUITES = {
    "switchbacks": SWITCHBACKS,
    "audio": ("VisualAudio", "KeeperChamber", "TrailRetry", "ScoreExit"),
    "journeys": ("Homecoming", "GrandTour"),
    "flow": ("TitleNavigation", "CampaignLifecycle", "CampaignRoute", "MapGateFlow", "TrailStation", "FieldFolio", "PackLedger", "RefitJourney", "Achievements", "Homecoming",
             "TrailLab", "BellChronicle", "JournalImprint", "AtlasCourse", "MailCoach", "Waystone", "BookPin", "Doorstep",
             "GrandTour", "WhiteNight", "RidgeFloor", "HighLine", "BellRun", "RidgeJourney", "PassExtension",
             "CourseRun", "PostRun", "CompassJourney", "SkiGrip", "WindPace",
             "SkiTurn", "SnowLoad", "SnowGearRecovery", "SnowNotes", "SnowImprint", "FrozenFerry", "QuarryRig",
             "FrozenFerrySight", "FlameBasin", "Cornice", "WindBridge", "SnowDistrict", "FoothillSnow", "GallerySnow", "UpperSnowfields",
             "TraverseNetwork", "SideContour", "Canopy", "WaterSteps", "KiteLofts", "OreStair", "StarReflections",
             "InstrumentPass", "OrchardDraft", "TideBalance", "ThreadShuttle", "ReedBreath", "WindWall",
             "LastLantern", "GlassRun", "CrosswindMill", "AfterimagePool",
             "SurveyRolls", "SurveyPaper", "SpineWeave", "SpineAccess", "RidgeBerth", "ReturnTrain", "FastView", "ShiftCage", "OuterReturns", "FoldedPass", "DriveRelay", *SWITCHBACKS),
    "animation": ("VisualAudio", "Blade", "EnemyState", "RiderRecovery", "LatePatrol",
                  "RegionalRoster", "BodyContact", "AlpineDuel", "FoundryCombat", "Workshop", "MotionContinuity", "FastView"),
}
JOURNEYS = {
    "keyboard": ("HomecomingAudit (keyboard)", "GrandTourAudit"),
    "controller": ("HomecomingAudit", "GrandTourAudit (controller)"),
}
JOURNEY_INPUTS = {label: device for device, pair in JOURNEYS.items() for label in pair}
JOURNEY_INPUTS["HomecomingAudit (keyboard, rematches, lifts)"] = "keyboard"


def profile_root():
    if sys.platform == "darwin":
        return Path.home() / "Library/Application Support"
    if os.name == "nt":
        return Path(os.environ["APPDATA"])
    return Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share")


def run(game, engine, args, label, marker=None, wind_reference=None, clocks=None):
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
                                text=True, errors="replace", timeout=5400 if "--fixed-fps" in args else 600)
    issues = re.search(r"(?m)^(?:SCRIPT ERROR|ERROR|WARNING):", result.stdout)
    ok = result.returncode == 0 and not issues and (not marker or marker in result.stdout)
    if ok and label in JOURNEY_INPUTS:
        device = JOURNEY_INPUTS[label]
        lines = [line for line in result.stdout.splitlines() if line.startswith("TOUR_INPUTS")]
        expected = (r"TOUR_INPUTS keyboard=0 controller=[1-9][0-9]*" if device == "controller"
                    else r"TOUR_INPUTS keyboard=[1-9][0-9]* controller=0")
        ok = len(lines) == 1 and re.fullmatch(expected, lines[0]) is not None
        if not ok:
            print(f"Expected one {device}-only TOUR_INPUTS line for {label}, got {lines}")
    if ok and clocks is not None and any(label in pair for pair in JOURNEYS.values()):
        timing = re.findall(r"^TOUR_CLOCK (.*)$", result.stdout, re.MULTILINE)
        try:
            samples = json.loads(timing[0]) if len(timing) == 1 else None
        except json.JSONDecodeError:
            samples = None
        ok = (isinstance(samples, list) and len(samples) == 3
              and all(type(t) is int for t in samples)
              and samples[0] >= samples[1] >= samples[2] > 0)
        if ok:
            clocks[label] = samples
        else:
            print(f"Expected one journey, playable and moving/combat clock for {label}, got {timing}")
    if ok and wind_reference is not None:
        trace = [line for line in result.stdout.splitlines() if line.startswith("WIND_TRACK ")]
        if not wind_reference:
            wind_reference.extend(trace)
        if not trace or trace != wind_reference:
            ok = False
            print("The wind changed the ski line between render rates.")
    print(f"{'PASS' if ok else 'FAIL'}  {label}", flush=True)
    if not ok:
        print(result.stdout[-6000:] if not issues else result.stdout[issues.start():][:6000])
    return ok


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--suite", choices=["all", *SUITES], default="all")
    parser.add_argument("--godot", default="godot")
    options = parser.parse_args()
    for tool in ("build_heading_font.py", "build_text_font.py", "build_menu_font.py"):
        script = str(GAME / "tools" / tool)
        cmd = ["uv", "run", script] if shutil.which("uv") else [sys.executable, script]
        if subprocess.run([*cmd, "--check"]).returncode:
            return 1
    # No untracked source sheets, local .godot cache, or player profile can mask a missing asset.
    # Leave the repository gallery and CI files out of the throwaway project.
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--", ".", ":(exclude)images/", ":(exclude).github/"],
        cwd=GAME,
    )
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
        if any(test.stem == "VisualAudioAudit" for test in tests):
            for builder in ("build_generated_atlases.py", "build_audio_assets.py"):
                if not (game / "tools" / builder).is_file():
                    raise SystemExit(f"Missing project tool: {builder}")
        cases = [(test.stem, ["res://tests/" + test.name]) for test in tests]
        if any(test.stem == "BellRunAudit" for test in tests):
            cases.append(("BellRunAudit (reverse)", ["res://tests/BellRunAudit.tscn", "--", "reverse"]))
        if any(test.stem == "HomecomingAudit" for test in tests):
            cases.append(("HomecomingAudit (keyboard)", ["res://tests/HomecomingAudit.tscn", "--", "keyboard"]))
            cases.append(("HomecomingAudit (keyboard, rematches, lifts)",
                          ["res://tests/HomecomingAudit.tscn", "--", "keyboard", "retry", "lifts"]))
        if any(test.stem == "GrandTourAudit" for test in tests):
            cases.append(("GrandTourAudit (controller)", ["res://tests/GrandTourAudit.tscn", "--", "controller"]))
        for name in SWITCHBACK_PADS:
            if any(test.stem == name for test in tests):
                cases.append((f"{name} (controller)", [f"res://tests/{name}.tscn", "--", "controller"]))
        if any(test.stem == "PrintCircuitAudit" for test in tests):
            scene = "res://tests/PrintCircuitAudit.tscn"
            cases.append(("PrintCircuitAudit (before mark)", [scene, "--", "before-mark"]))
            cases.append(("PrintCircuitAudit (after mark, controller)", [scene, "--", "controller", "after-mark"]))
        if any(test.stem == "MailCoachAudit" for test in tests):
            cases.append(("MailCoachAudit (keyboard)", ["res://tests/MailCoachAudit.tscn", "--", "keyboard"]))
        if any(test.stem == "CourseRunAudit" for test in tests):
            cases.append(("CourseRunAudit (keyboard)",
                          ["res://tests/CourseRunAudit.tscn", "--", "keyboard"]))
            cases.append(("CourseRunAudit (stick)",
                          ["res://tests/CourseRunAudit.tscn", "--", "stick"]))
        passed = total = 0
        wind_reference = []
        clocks = {}
        for label, args in cases:
            wind = label == "WindPaceAudit"
            # One slow draw can span the skier's entire approach buffer.
            if wind:
                rates = (60, 30, 120)
            elif label == "FastViewAudit":
                rates = (60, 30, 120, 8)
            elif label in ("TitleNavigationAudit", "BellChronicleAudit", "JournalImprintAudit", "AchievementsAudit", "NarrativeFlowAudit",
                           "SkiTurnAudit", "SnowLoadAudit", "SnowGearRecoveryAudit", "SnowNotesAudit", "SnowImprintAudit",
                           "FrozenFerryAudit", "FrozenFerrySightAudit", "QuarryRigAudit", "FlameBasinAudit", "CorniceAudit", "WindBridgeAudit",
                           "TraverseNetworkAudit", "WaterStepsAudit", "KiteLoftsAudit", "OreStairAudit", "FoundryCombatAudit",
                           "StarReflectionsAudit", "InstrumentPassAudit", "OrchardDraftAudit", "TideBalanceAudit",
                           "ThreadShuttleAudit", "ReedBreathAudit", "WindWallAudit",
                           "LastLanternAudit", "GlassRunAudit", "CrosswindMillAudit", "AfterimagePoolAudit", "ShiftCageAudit", "OuterReturnsAudit",
                           "FoldedPassAudit", "DriveRelayAudit", "DoorstepAudit", "RidgeBerthAudit", *SWITCHBACK_RATES):
                rates = (60, 8, 120)
            elif label.startswith(("CourseRunAudit", "PostRunAudit", "FoothillSnowAudit", "UpperSnowfieldsAudit",
                                   "GallerySnowAudit", "CanopyAudit")):
                rates = (60, 8)
            else:
                rates = (60,)
            for fps in rates:
                title = f"{label} ({fps} fps)" if len(rates) > 1 else label
                limit = 470000 if "Journey" in label or label.startswith(("Homecoming", "PassExtension")) else 42000
                if label.startswith("PrintCircuitAudit") or label in (
                        "RidgeFloorAudit", "HighLineAudit", "PostRunAudit", "SpineWeaveAudit", "FoldedPassAudit"):
                    limit = 125000
                if label.startswith("FirstAscent") or label == "CanopyAudit":
                    limit = 165000
                if label == "SideContourAudit":
                    limit = 190000
                if label.startswith("GrandTourAudit"):
                    limit = 1500000
                command = ["--fixed-fps", str(fps), "--quit-after", str(limit), *args]
                if label == "PostRunAudit" and fps == 8:
                    # Reloading restores health. Keep the normal duel on one uninterrupted save.
                    title = f"{label} (resume, {fps} fps)"
                    command.extend(["--", "resume"])
                if label == "ScoreExitAudit":
                    # AudioServer mixes in wall time, not simulated physics ticks.
                    command = ["--audio-driver", "Dummy", "--max-fps", "60", "--quit-after", "240", *args]
                passed += run(game, options.godot, command, title, "AUDIT_OK",
                              wind_reference if wind else None, clocks)
                total += 1
        for device, (main, full) in JOURNEYS.items():
            if main not in clocks or full not in clocks:
                continue
            for trip in (main, full):
                ticks = clocks[trip]
                print(f"{trip}: {ticks} physics ticks (journey, playable, moving/combat)")
            # Report pace without prescribing how long a successful route should take.
            ratios = [a/b for a, b in zip(clocks[full], clocks[main])]
            print(f"Collection / main route ({device}): " + ", ".join(f"{value:.3f}x" for value in ratios))
        print(f"{passed}/{total} audits passed")
        return int(passed != total)


if __name__ == "__main__":
    sys.exit(main())
