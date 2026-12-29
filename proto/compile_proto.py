#!/usr/bin/env python3
"""Compiles the `.proto` files of one `proto_library` and checks them against its `deps`.

Usage: compile_proto.py <request.json> <output.desc> <protoc command...>
"""

from __future__ import annotations

import json
import subprocess
import sys
import tempfile
from collections.abc import Iterator
from pathlib import Path


def main() -> None:
    request_path, output, *protoc = sys.argv[1:]
    request = json.loads(Path(request_path).read_text(encoding="utf-8"))
    descriptor_sets = {path: Path(path).read_bytes() for path in request["dep_descriptor_sets"]}
    # Checked before compiling, because protoc silently uses the first of several files with one import path.
    exit_on_problems(find_conflicts(descriptor_sets))
    compile_sources(protoc, request, b"".join(descriptor_sets.values()), output)
    compiled = Path(output).read_bytes()
    exit_on_problems(find_conflicts({**descriptor_sets, output: compiled}))
    if request["import_paths"]:
        exit_on_problems(find_dep_mismatches(compiled, set(request["import_paths"]), request["deps"]))


def compile_sources(protoc: list[str], request: dict, dep_descriptors: bytes, output: str) -> None:
    if not request["import_paths"]:
        Path(output).write_bytes(b"")
        return
    # Concatenated `FileDescriptorSet` messages form one valid message, so any number of deps fits in one file.
    with tempfile.NamedTemporaryFile(suffix=".desc") as dep_file:
        dep_file.write(dep_descriptors)
        dep_file.flush()
        command = [
            *protoc,
            f"--proto_path={request['proto_path']}",
            f"--descriptor_set_in={dep_file.name}",
            f"--descriptor_set_out={output}",
            "--include_source_info",
            "--retain_options",
            *request["import_paths"],
        ]
        if returncode := subprocess.run(command, check=False).returncode:
            sys.exit(returncode)


def find_conflicts(descriptor_sets: dict[str, bytes]) -> list[str]:
    """Describes import paths that have different contents in two descriptor sets."""
    seen: dict[str, tuple[bytes, str]] = {}
    problems = []
    for path, descriptor_set in descriptor_sets.items():
        for file in file_descriptors(descriptor_set):
            name = string_fields(file, NAME_FIELD)[0]
            existing, existing_path = seen.setdefault(name, (file, path))
            if existing != file:
                problems.append(f"conflicting import path '{name}': different files in {existing_path} and {path}")
    return problems


def find_dep_mismatches(compiled: bytes, own_paths: set[str], deps: dict[str, list[str]]) -> list[str]:
    """Describes `deps` that no file imports, and imports that no direct dep provides."""
    imports = {path for file in file_descriptors(compiled) for path in string_fields(file, DEPENDENCY_FIELD)} - own_paths
    unused = [
        f"unused dep {label}: none of {paths} are imported"
        for label, paths in deps.items()
        if imports.isdisjoint(paths)
    ]
    provided = {path for paths in deps.values() for path in paths}
    missing = [f"missing direct dep for import '{path}'" for path in sorted(imports - provided)]
    return unused + missing


def exit_on_problems(problems: list[str]) -> None:
    if problems:
        sys.exit("\n".join(problems))


# Field numbers from `google/protobuf/descriptor.proto`.
FILE_FIELD = 1
NAME_FIELD = 1
DEPENDENCY_FIELD = 3


def file_descriptors(descriptor_set: bytes) -> list[bytes]:
    return [value for number, value in length_delimited_fields(descriptor_set) if number == FILE_FIELD]


def string_fields(message: bytes, field_number: int) -> list[str]:
    return [value.decode("utf-8") for number, value in length_delimited_fields(message) if number == field_number]


def length_delimited_fields(message: bytes) -> Iterator[tuple[int, bytes]]:
    """Yields the number and bytes of each string or message field, skipping integers."""
    position = 0
    while position < len(message):
        tag, position = read_varint(message, position)
        value, position = read_varint(message, position)
        wire_type = tag & 7
        if wire_type == 2:
            yield tag >> 3, message[position : position + value]
            position += value
        elif wire_type != 0:
            raise ValueError(f"unexpected wire type {wire_type} in a file descriptor")


def read_varint(message: bytes, position: int) -> tuple[int, int]:
    value = shift = 0
    while True:
        byte = message[position]
        position += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, position
        shift += 7


if __name__ == "__main__":
    main()
