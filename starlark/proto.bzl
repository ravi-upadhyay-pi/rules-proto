"""Build-system-agnostic import-path and `compile_proto` invocation helpers."""

def collect_direct_sources(package, srcs):
    """Maps `(short_path, value)` pairs (or an explicit dict) to import paths, validating paths and duplicates."""
    direct_sources = {}
    if type(srcs) == "dict":
        for import_path, value in srcs.items():
            error = validate_import_path(import_path)
            if error:
                return {}, error
            direct_sources[import_path] = value
        return direct_sources, None
    for short_path, value in srcs:
        error = validate_import_path(short_path)
        if error:
            return {}, error
        import_path = join_import_path(package, short_path)
        error = validate_import_path(import_path)
        if error:
            return {}, error
        if import_path in direct_sources:
            return {}, "two files in `srcs` have the import path `{}`".format(import_path)
        direct_sources[import_path] = value
    return direct_sources, None

def join_import_path(package, rel_path):
    """Joins `package` and `rel_path` into a slash-separated `.proto` import path."""
    pkg = package.strip("/")
    rel = rel_path.lstrip("/")
    if pkg == "":
        return rel
    if rel == "":
        return pkg
    return pkg + "/" + rel

def validate_import_path(import_path):
    """Returns an error string when `import_path` is empty, absolute, contains `\\`, or has empty/`.`/`..` segments."""
    if not import_path:
        return "invalid import path `{}`: must not be empty".format(import_path)
    if import_path.startswith("/") or import_path.endswith("/"):
        return "invalid import path `{}`: must not start or end with `/`".format(import_path)
    if "\\" in import_path:
        return "invalid import path `{}`: must not contain `\\`".format(import_path)
    for segment in import_path.split("/"):
        if segment in ("", ".", ".."):
            return "invalid import path `{}`: contains invalid segment `{}`".format(import_path, segment)
    return None

def compile_proto_request(dep_descriptor_sets, deps_direct_import_paths, direct_import_paths, proto_path):
    """Builds the JSON request payload consumed by `tools/compile_proto.blood`."""
    return {
        "dep_descriptor_sets": dep_descriptor_sets,
        "deps": deps_direct_import_paths,
        "import_paths": direct_import_paths,
        "proto_path": proto_path,
    }

def compile_proto_args(compile_proto, request, output, protoc):
    """Builds the positional argument list for `tools/compile_proto.blood`."""
    return [compile_proto, request, output, protoc]
