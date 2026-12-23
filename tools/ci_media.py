"""Select and verify only the Git LFS objects consumed by a CI job. Run from the repository root."""

import argparse
import hashlib
import json
import os
import subprocess
from pathlib import Path

from build_magazine_site import LANDING_FILES, MAIN_AUDIO, WIDOW_AUDIO, sewer_siege

CATALOG = "audio/drain-damage-sound-auditions.html"
REGISTRY = "audio/sound-registry.json"
AUDIO_INPUTS = (
    ".gitattributes", ".github/workflows/audio-auditions.yml", "tools/ci_media.py",
    "tools/build_sound_auditions.py", "tests/test_sound_auditions.py", REGISTRY, CATALOG,
    "audio/sources/starter-weapons-audition-v1/index.html", "bestiary/*/monster.json",
    "scripts/*audio.gd", "scripts/game.gd", "scripts/title_screen.gd", "scripts/music_director.gd",
    "scripts/basement_platforms.gd", "handoffs/level-two-flush-audio*.json", "data/*audio.json",
    "data/combat.json", "data/level-two-flush.json", "data/level-two-ride.json",
)


def audio_files() -> set[str]:
    """Include retained alternatives and repeated demos as well as current sounds."""
    files = set()
    for sound in json.loads(Path(REGISTRY).read_text())["sounds"]:
        files.update(sound["paths"])
        for option in sound["alternatives"]:
            files.add(option["path"])
            if "repeated_path" in option:
                files.add(option["repeated_path"])
    return files


def relevant(base: str) -> bool:
    """Run conservatively for manual dispatch, new branches and unavailable push parents."""
    if not base or not base.strip("0"):
        return True
    result = subprocess.run(
        ["git", "diff", "--quiet", base, "HEAD", "--", *AUDIO_INPUTS, *sorted(audio_files())],
        check=False,
    )
    return result.returncode != 0


def media(job: str) -> dict[str, str]:
    """Read object identities from the commit, independent of local checkout hydration."""
    if job == "audio":
        wanted = audio_files()
    else:
        wanted = {f"marketing/landing-page/{name}" for name in LANDING_FILES}
        wanted.update(WIDOW_AUDIO.values())
        wanted.update(MAIN_AUDIO.values())
        wanted.update(sewer_siege.INPUTS)
        wanted.update(sewer_siege.inventory(Path.cwd())[1].values())
        wanted.update({CATALOG, "marketing/magazine/current.pdf"})
    objects = {}
    inventory = subprocess.check_output(["git", "lfs", "ls-files", "--json", "HEAD"])
    for entry in json.loads(inventory)["files"]:
        path = entry["name"]
        if path in wanted or (job == "pages" and path.startswith("storybook/")):
            objects[path] = entry["oid"]
    return objects


def hydrate(objects: dict[str, str]) -> None:
    """Pull missing objects only and verify even restored cache bytes against the commit."""
    if not objects:
        raise ValueError("Empty media selection")
    paths = sorted(objects)
    if any(any(char in path for char in ",*?[]!\\") for path in paths):
        raise ValueError("Unsafe Git LFS include pattern")
    for start in range(0, len(paths), 400):
        include = ",".join(paths[start:start + 400])
        subprocess.run(["git", "lfs", "pull", "--include", include, "--exclude="], check=True)
    for path, oid in objects.items():
        with Path(path).open("rb") as stream:
            if hashlib.file_digest(stream, "sha256").hexdigest() != oid:
                raise ValueError(f"Unresolved or corrupt media: {path}")


def main() -> None:
    """Emit workflow outputs or hydrate the selected objects after cache restoration."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("job", choices=["audio", "pages"])
    parser.add_argument("--hydrate", action="store_true")
    parser.add_argument("--base", default="")
    args = parser.parse_args()
    if args.hydrate:
        hydrate(media(args.job))
        return
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as output:
        if args.job == "audio" and not relevant(args.base):
            print("No audio inputs changed. Skipping media downloads.")
            print("needed=false", file=output)
            return
        identities = sorted(set(media(args.job).values()))
        key = hashlib.sha256("\n".join(identities).encode()).hexdigest()
        print(f"Selected {len(identities)} unique {args.job} objects.")
        print(f"needed=true\nkey={key}", file=output)


if __name__ == "__main__":
    main()
