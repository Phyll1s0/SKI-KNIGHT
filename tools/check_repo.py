"""Check tracked references without importing the game or downloading artwork."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import unquote, urlsplit


def git_files(*args):
    data = subprocess.check_output(["git", "ls-files", "-z", *args])
    return set(data.decode().split("\0")) - {""}


# Match Git's spelling even on case-insensitive filesystems. Sparse paths remain
# in the index while local deletions disappear from the set of valid targets.
os.chdir(Path(__file__).resolve().parents[1])
files = git_files() - git_files("--deleted")
directories = {p.as_posix() for name in files for p in Path(name).parents}
errors = []
references = 0
links = 0


def check_resource(source, line, path):
    global references
    references += 1
    if path not in files:
        errors.append(f"{source}:{line}: missing res://{path}")


for required in ("build/.gdignore", "images/.gdignore", "tools/export/.gdignore"):
    if required not in files:
        errors.append(f"Missing {required}")

for name in ("project.godot", "export_presets.cfg"):
    if name not in files:
        sys.exit(f"Missing {name}")
    config = Path(name).read_text(encoding="utf-8")
    if name == "project.godot" and not re.search(r'^run/main_scene\s*=\s*"res://[^"]+\.tscn"', config, re.M):
        errors.append(f"{name}: expected a main scene under res://")
    for line, text in enumerate(config.splitlines(), 1):
        match = re.match(r'^[\w/]+\s*=\s*"\*?res://([^"]+)"', text)
        if match:
            check_resource(name, line, match[1])

# Ignore dynamically assembled filenames. Godot's campaign suites cover those.
scene = re.compile(r'^\[ext_resource\b.*?\bpath="res://([^"]+)"')
script = re.compile(
    r"""\b(?:pre)?load\s*\(\s*["']res://([^"']+)["']\s*\)"""
    r"""|^\s*extends\s+["']res://([^"']+)["']"""
)
for name in sorted(files):
    if not name.startswith(("autoload/", "scripts/", "scenes/", "tests/", "tools/")):
        continue
    if name.endswith((".tscn", ".gd")):
        pattern = scene if name.endswith(".tscn") else script
        for line, text in enumerate(Path(name).read_text(encoding="utf-8").splitlines(), 1):
            if text.lstrip().startswith("#"):
                continue
            for match in pattern.finditer(text):
                check_resource(name, line, match[match.lastindex])
    elif name.endswith(".json"):
        try:
            json.loads(Path(name).read_text(encoding="utf-8"))
        except json.JSONDecodeError as error:
            errors.append(f"{name}:{error.lineno}: {error.msg}")
    elif name.endswith(".py"):
        compile(Path(name).read_bytes(), name, "exec")

# Headings provide the regular GitHub links. Keep explicit IDs for older URLs.
page = Path("README.md").read_text(encoding="utf-8")
titles = re.findall(r"^#{1,6} +(.+)$", page, re.M)
anchors = {re.sub(r"[^\w -]", "", title.lower()).replace(" ", "-") for title in titles}
for alias in re.findall(r'<a id="([^"]+)"', page):
    if alias in anchors:
        errors.append(f"README.md: duplicate anchor #{alias}")
    anchors.add(alias)

for line, text in enumerate(page.splitlines(), 1):
    for target in re.findall(r'(?:\]\(|\b(?:href|src)=")([^)"\s]+)', text):
        url = urlsplit(target)
        if url.scheme or url.netloc:
            continue
        links += 1
        path = unquote(url.path).removeprefix("./").rstrip("/")
        if path and path not in files and path not in directories:
            errors.append(f"README.md:{line}: missing {target}")
        if not path and url.fragment and url.fragment not in anchors:
            errors.append(f"README.md:{line}: missing anchor {target}")

if errors:
    sys.exit("\n".join(errors))
print(f"Checked {references} Godot references and {links} local README links.")
