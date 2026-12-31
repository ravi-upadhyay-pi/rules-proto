"""Test rules for `proto_library` providers, compilation checks, `srcs` validation, and Starlark purity."""

load(
    "//rules:defs.bzl",
    "ProtoInfo",
    "collect_direct_sources",
    "compile_proto_command",
    "proto_library_attrs",
)

_ASSERTIONS_ATTR = {"_assertions": attrs.exec_dep(providers = [RunInfo], default = "//tests:assertions")}

def _merge_attrs(*groups):
    merged = {}
    for group in groups:
        merged.update(group)
    return merged

def _proto_sources_test_impl(ctx):
    info = ctx.attrs.target[ProtoInfo]
    sources = list(info.transitive_sources.traverse()) if ctx.attrs.transitive else [info.direct_sources]
    return _equal_test(
        ctx,
        expected = _manifest(ctx.attrs.expected.items()),
        actual = _manifest([(path, src.short_path) for named in sources for path, src in named.items()]),
    )

proto_sources_test = rule(
    doc = "Passes when `target` provides exactly the `expected` files, given as a dict from import path to file path.",
    impl = _proto_sources_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {
        "expected": attrs.dict(attrs.string(), attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
        "transitive": attrs.bool(default = False),
    }),
    is_test = True,
)

def _descriptor_set_test_impl(ctx):
    return _single_test(
        ctx,
        cmd_args(ctx.attrs._assertions[RunInfo], "not_empty", ctx.attrs.target[ProtoInfo].descriptor_set),
    )

descriptor_set_test = rule(
    doc = "Passes when the descriptor set of `target` is not empty.",
    impl = _descriptor_set_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {"target": attrs.dep(providers = [ProtoInfo])}),
    is_test = True,
)

def _empty_descriptor_set_test_impl(ctx):
    return _single_test(
        ctx,
        cmd_args(ctx.attrs._assertions[RunInfo], "empty", ctx.attrs.target[ProtoInfo].descriptor_set),
    )

empty_descriptor_set_test = rule(
    doc = "Passes when the descriptor set of `target` is strictly zero bytes.",
    impl = _empty_descriptor_set_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {"target": attrs.dep(providers = [ProtoInfo])}),
    is_test = True,
)

def _descriptor_files_test_impl(ctx):
    command = cmd_args(ctx.attrs._assertions[RunInfo], "descriptor_files", ctx.attrs.target[ProtoInfo].descriptor_set)
    command.add(ctx.attrs.expected)
    return _single_test(ctx, command)

descriptor_files_test = rule(
    doc = "Passes when `target.descriptor_set` contains exactly the `expected` file names.",
    impl = _descriptor_files_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {
        "expected": attrs.list(attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
    }),
    is_test = True,
)

def _transitive_descriptor_sets_test_impl(ctx):
    descriptor_sets = ctx.attrs.target[ProtoInfo].transitive_descriptor_sets.traverse()
    return _equal_test(
        ctx,
        expected = sorted(ctx.attrs.expected),
        actual = sorted([descriptor_set.short_path for descriptor_set in descriptor_sets]),
    )

transitive_descriptor_sets_test = rule(
    doc = "Passes when `target` provides exactly the `expected` descriptor set files.",
    impl = _transitive_descriptor_sets_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {
        "expected": attrs.list(attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
    }),
    is_test = True,
)

def _compile_test_impl(ctx):
    direct_sources, error = collect_direct_sources(ctx.label.package, ctx.attrs.srcs)
    if error:
        fail("{}: {}".format(ctx.label.raw_target(), error))
    command = cmd_args(
        ctx.attrs._assertions[RunInfo],
        "compile",
        ctx.attrs.expected_error,
        # `assertions` replaces `{output}` with a temporary file.
        compile_proto_command(ctx, direct_sources, "{output}"),
    )
    return _single_test(ctx, command)

compile_test = rule(
    doc = "Runs the compile command of a `proto_library` with the same `srcs` and `deps`. Passes when it fails with `expected_error`, or succeeds if that is empty.",
    impl = _compile_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, proto_library_attrs(), {
        "expected_error": attrs.string(default = ""),
    }),
    is_test = True,
)

def _direct_sources_error_test_impl(ctx):
    _, error = collect_direct_sources(ctx.label.package, ctx.attrs.srcs)
    return _equal_test(ctx, expected = [ctx.attrs.expected], actual = [error or ""])

direct_sources_error_test = rule(
    doc = "Passes when `srcs` are rejected with the `expected` error.",
    impl = _direct_sources_error_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {
        "expected": attrs.string(),
        "srcs": attrs.named_set(attrs.source()),
    }),
    is_test = True,
)

def _starlark_purity_test_impl(ctx):
    command = cmd_args(ctx.attrs._assertions[RunInfo], "starlark_purity", "--starlark")
    command.add(ctx.attrs.starlark_rules[DefaultInfo].default_outputs)
    command.add("--weld")
    command.add(ctx.attrs.weld_rules[DefaultInfo].default_outputs)
    return _single_test(ctx, command)

starlark_purity_test = rule(
    doc = "Verifies `//starlark:rules` stays build-system-agnostic and `//rules:rules` loads from it.",
    impl = _starlark_purity_test_impl,
    attrs = _merge_attrs(_ASSERTIONS_ATTR, {
        "starlark_rules": attrs.dep(providers = [DefaultInfo]),
        "weld_rules": attrs.dep(providers = [DefaultInfo]),
    }),
    is_test = True,
)

def _archive_impl(ctx):
    entries = {src.short_path: src for src in ctx.attrs.srcs}
    archive = ctx.actions.copied_dir("archive", entries)
    return [DefaultInfo(
        default_output = archive,
        sub_targets = {
            path: [DefaultInfo(default_output = archive.project(path))]
            for path in entries.keys()
        },
    )]

archive = rule(
    doc = "Stands in for a downloaded archive: one directory with a subtarget per file.",
    impl = _archive_impl,
    attrs = {"srcs": attrs.list(attrs.source())},
)

def _proto_subtargets_impl(ctx):
    return [DefaultInfo(
        sub_targets = {
            name: [DefaultInfo(default_output = dep[ProtoInfo].descriptor_set), dep[ProtoInfo]]
            for name, dep in ctx.attrs.deps.items()
        },
    )]

proto_subtargets = rule(
    doc = "Exposes multiple `ProtoInfo` providers as subtargets on one rule.",
    impl = _proto_subtargets_impl,
    attrs = {"deps": attrs.dict(attrs.string(), attrs.dep(providers = [ProtoInfo]))},
)

def _manifest(named_paths):
    return sorted(["{} = {}".format(import_path, path) for import_path, path in named_paths])

def _single_test(ctx, command):
    return [
        DefaultInfo(),
        TestInfo(
            name = ctx.label.name,
            command = command,
            run_from_project_root = False,
            type = "weld",
        ),
    ]

def _equal_test(ctx, expected, actual):
    return _single_test(
        ctx,
        cmd_args(
            ctx.attrs._assertions[RunInfo],
            "equal",
            ctx.actions.write("expected.txt", "\n".join(expected)),
            ctx.actions.write("actual.txt", "\n".join(actual)),
        ),
    )
