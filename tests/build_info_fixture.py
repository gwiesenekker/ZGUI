"""Recreate unsubstituted generator sources even inside a Git source archive."""
from pathlib import Path
import re


def generator_fixture(folder, name='generate_build_info.pas'):
    source = (Path(__file__).resolve().parents[1] / 'tools' / name).read_text()
    source, count = re.subn(
        r"((?:ARCHIVE_COMMIT|ArchiveCommit) = ')(?:[0-9a-f]{40,64}|\$Format:%H\$)'",
        r"\g<1>$Format:%H$'", source)
    assert count == 1, name
    target = folder / name
    target.write_text(source)
    return target
