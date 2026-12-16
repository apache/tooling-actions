# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.

"""Compute the SWHID of the source tree contained in a release archive.

The entries of the tar stream are hashed as they are read, without extracting them,
and the directory SWHID (https://swhid.org/) of its single top-level directory
is computed with swh.model (https://gitlab.softwareheritage.org/swh/devel/swh-model).
For an archive created by git archive, it is swh:1:dir:<tree id> of the archived tree,
unless git attributes altered the archive content:
export-ignore and export-subst,
but also line ending conversion (text, eol, core.autocrlf) and clean/smudge filters,
since git archive applies the same conversions as a checkout.

The results are printed as key=value lines, which can be appended to GITHUB_OUTPUT:
swhid and swh-model-version.
"""

import argparse
import bz2
import gzip
import importlib.metadata
import lzma
import os
import sys
import tarfile
import zlib
from pathlib import Path
from typing import IO

from swh.model.hashutil import MultiHash
from swh.model.model import Directory, DirectoryEntry

DIRECTORY = 0o040000
FILE = 0o100644
EXECUTABLE = 0o100755
SYMLINK = 0o120000

# A directory maps entry names to subdirectories or to (permissions, sha1_git) pairs of files.
Tree = dict[bytes, "Tree | tuple[int, bytes]"]


class Error(Exception):
    pass


def blob_id(data: IO[bytes], length: int) -> bytes:
    return MultiHash.from_file(data, hash_names=["sha1_git"], length=length).digest()["sha1_git"]


def directory_id(tree: Tree) -> bytes:
    entries = []
    for name, node in tree.items():
        if isinstance(node, dict):
            entries.append(DirectoryEntry(name=name, type="dir", perms=DIRECTORY, target=directory_id(node)))
        else:
            perms, target = node
            entries.append(DirectoryEntry(name=name, type="file", perms=perms, target=target))
    return Directory(entries=tuple(entries)).id


class StrictTarInfo(tarfile.TarInfo):
    """Fail on a truncated or invalid header, which tarfile otherwise takes for the end of the archive."""

    @classmethod
    def fromtarfile(cls, tar: tarfile.TarFile) -> tarfile.TarInfo:
        try:
            return super().fromtarfile(tar)
        except tarfile.EOFHeaderError:
            # A block of zeros: the end-of-archive marker
            raise
        except tarfile.HeaderError as e:
            raise tarfile.ReadError(f"Truncated or invalid archive: {e}") from e


def open_archive(path: Path) -> IO[bytes]:
    """Open an archive, decompressing it with a module that reads every compressed member and checks the trailers."""
    with path.open("rb") as file:
        magic = file.read(6)
    if magic.startswith(b"\x1f\x8b"):
        return gzip.open(path)
    if magic.startswith(b"BZh"):
        return bz2.open(path)
    if magic.startswith(b"\xfd7zXZ\x00"):
        return lzma.open(path)
    return path.open("rb")


def tar_swhid(fileobj: IO[bytes], archive_directory: str = "") -> str:
    """Return the directory SWHID of the single top-level directory of an uncompressed tar stream.

    The stream is read to its end, so that a decompressor checks its trailers.
    """
    root: Tree = {}
    with tarfile.open(fileobj=fileobj, mode="r|", tarinfo=StrictTarInfo) as tar:
        for member in tar:
            parts = [os.fsencode(part) for part in member.name.split("/")]
            if member.name.startswith("/") or any(part in (b"", b".", b"..") for part in parts):
                raise Error(f"Unsupported path in the archive: {member.name}")
            parent = root
            for part in parts[:-1]:
                parent = parent.setdefault(part, {})
                if not isinstance(parent, dict):
                    raise Error(f"Unsupported path in the archive: {member.name}")
            name = parts[-1]
            if member.isdir():
                if not isinstance(parent.setdefault(name, {}), dict):
                    raise Error(f"Unsupported path in the archive: {member.name}")
            elif isinstance(parent.get(name), dict):
                # A file must not replace a directory, in the same way as a directory must not replace a file above.
                raise Error(f"Unsupported path in the archive: {member.name}")
            elif member.isreg():
                perms = EXECUTABLE if member.mode & 0o111 else FILE
                parent[name] = (perms, blob_id(tar.extractfile(member), member.size))
            elif member.issym():
                target = os.fsencode(member.linkname)
                parent[name] = (SYMLINK, MultiHash.from_data(target, hash_names=["sha1_git"]).digest()["sha1_git"])
            else:
                raise Error(f"Unsupported entry type in the archive: {member.name}")
    # Read the rest of the stream, such as the padding after the end-of-archive marker.
    while fileobj.read(1 << 20):
        pass

    entries = sorted(os.fsdecode(name) for name in root)
    if len(entries) != 1 or (archive_directory and entries != [archive_directory]):
        expected = f"the single directory {archive_directory}/" if archive_directory else "a single directory"
        raise Error(f"Expected the archive to contain {expected}, found: {entries}")
    top = root[os.fsencode(entries[0])]
    if not isinstance(top, dict):
        raise Error(f"Expected the archive to contain a single directory, found the file {entries[0]}")
    return f"swh:1:dir:{directory_id(top).hex()}"


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("archive", type=Path, help="source archive (.tar, .tar.gz, .tar.bz2 or .tar.xz)")
    parser.add_argument("--archive-directory", default="", help="expected name of the single top-level directory inside the archive")
    args = parser.parse_args(argv)

    try:
        with open_archive(args.archive) as archive:
            swhid = tar_swhid(archive, args.archive_directory)
    # EOFError: truncated compressed stream; OSError: invalid gzip or bzip2 stream or unreadable file
    except (Error, tarfile.TarError, EOFError, OSError, lzma.LZMAError, zlib.error) as e:
        sys.exit(f"error: {e}")

    print(f"swhid={swhid}")
    print(f"swh-model-version={importlib.metadata.version('swh.model')}")


if __name__ == "__main__":
    main()
