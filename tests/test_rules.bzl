"""Test rules for `proto_library` providers, compilation checks, `srcs` validation, and Starlark purity."""

load("//buck2:defs.bzl", "ProtoInfo", "collect_direct_sources", "compile_proto_command", "proto_library_attrs")

_ASSERTIONS_ATTR = {"_assertions": attrs.exec_dep(providers = [RunInfo], default = "//tests:assertions")}

def _proto_sources_test_impl(ctx: AnalysisContext) -> list[Provider]:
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
    attrs = _ASSERTIONS_ATTR | {
        "expected": attrs.dict(attrs.string(), attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
        "transitive": attrs.bool(default = False),
    },
)

def _descriptor_set_test_impl(ctx: AnalysisContext) -> list[Provider]:
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [ctx.attrs._assertions[RunInfo], "not_empty", ctx.attrs.target[ProtoInfo].descriptor_set],
            run_from_project_root = True,
        ),
    ]

descriptor_set_test = rule(
    doc = "Passes when the descriptor set of `target` is not empty.",
    impl = _descriptor_set_test_impl,
    attrs = _ASSERTIONS_ATTR | {"target": attrs.dep(providers = [ProtoInfo])},
)

def _empty_descriptor_set_test_impl(ctx: AnalysisContext) -> list[Provider]:
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [ctx.attrs._assertions[RunInfo], "empty", ctx.attrs.target[ProtoInfo].descriptor_set],
            run_from_project_root = True,
        ),
    ]

empty_descriptor_set_test = rule(
    doc = "Passes when the descriptor set of `target` is strictly zero bytes.",
    impl = _empty_descriptor_set_test_impl,
    attrs = _ASSERTIONS_ATTR | {"target": attrs.dep(providers = [ProtoInfo])},
)

def _descriptor_files_test_impl(ctx: AnalysisContext) -> list[Provider]:
    command = cmd_args(ctx.attrs._assertions[RunInfo], "descriptor_files", ctx.attrs.target[ProtoInfo].descriptor_set)
    command.add(ctx.attrs.expected)
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [command],
            run_from_project_root = True,
        ),
    ]

descriptor_files_test = rule(
    doc = "Passes when `target.descriptor_set` contains exactly the `expected` file names.",
    impl = _descriptor_files_test_impl,
    attrs = _ASSERTIONS_ATTR | {
        "expected": attrs.list(attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
    },
)

def _transitive_descriptor_sets_test_impl(ctx: AnalysisContext) -> list[Provider]:
    descriptor_sets = ctx.attrs.target[ProtoInfo].transitive_descriptor_sets.traverse()
    return _equal_test(
        ctx,
        expected = sorted(ctx.attrs.expected),
        actual = sorted([descriptor_set.short_path for descriptor_set in descriptor_sets]),
    )

transitive_descriptor_sets_test = rule(
    doc = "Passes when `target` provides exactly the `expected` descriptor set files.",
    impl = _transitive_descriptor_sets_test_impl,
    attrs = _ASSERTIONS_ATTR | {
        "expected": attrs.list(attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
    },
)

def _compile_test_impl(ctx: AnalysisContext) -> list[Provider]:
    direct_sources, error = collect_direct_sources(ctx.label.package, ctx.attrs.srcs)
    if error:
        fail("{}: {}".format(ctx.label.raw_target(), error))
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [
                ctx.attrs._assertions[RunInfo],
                "compile",
                ctx.attrs.expected_error,
                # `assertions` replaces `{output}` with a temporary file.
                compile_proto_command(ctx, direct_sources, "{output}"),
            ],
            run_from_project_root = True,
        ),
    ]

compile_test = rule(
    doc = "Runs the compile command of a `proto_library` with the same `srcs` and `deps`. Passes when it fails with `expected_error`, or succeeds if that is empty.",
    impl = _compile_test_impl,
    attrs = _ASSERTIONS_ATTR | proto_library_attrs() | {
        "expected_error": attrs.string(default = ""),
    },
)

def _direct_sources_error_test_impl(ctx: AnalysisContext) -> list[Provider]:
    _, error = collect_direct_sources(ctx.label.package, ctx.attrs.srcs)
    return _equal_test(ctx, expected = [ctx.attrs.expected], actual = [error or ""])

direct_sources_error_test = rule(
    doc = "Passes when `srcs` are rejected with the `expected` error.",
    impl = _direct_sources_error_test_impl,
    attrs = _ASSERTIONS_ATTR | {
        "expected": attrs.string(),
        "srcs": attrs.named_set(attrs.source()),
    },
)

def _starlark_purity_test_impl(ctx: AnalysisContext) -> list[Provider]:
    command = cmd_args(ctx.attrs._assertions[RunInfo], "starlark_purity", "--starlark")
    command.add(ctx.attrs.starlark_rules[DefaultInfo].default_outputs)
    command.add("--buck2")
    command.add(ctx.attrs.buck2_rules[DefaultInfo].default_outputs)
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [command],
            run_from_project_root = True,
        ),
    ]

starlark_purity_test = rule(
    doc = "Verifies `//starlark:rules` stays build-system-agnostic and `//buck2:rules` loads from it.",
    impl = _starlark_purity_test_impl,
    attrs = _ASSERTIONS_ATTR | {
        "buck2_rules": attrs.dep(providers = [DefaultInfo]),
        "starlark_rules": attrs.dep(providers = [DefaultInfo]),
    },
)

def _archive_impl(ctx: AnalysisContext) -> list[Provider]:
    archive = ctx.actions.copied_dir("archive", {src.short_path: src for src in ctx.attrs.srcs})
    return [DefaultInfo(
        default_output = archive,
        sub_targets = {
            src.short_path: [DefaultInfo(default_output = archive.project(src.short_path))]
            for src in ctx.attrs.srcs
        },
    )]

archive = rule(
    doc = "Stands in for a downloaded archive: one directory with a subtarget per file.",
    impl = _archive_impl,
    attrs = {"srcs": attrs.list(attrs.source())},
)

def _proto_subtargets_impl(ctx: AnalysisContext) -> list[Provider]:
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

def _manifest(named_paths: list[(str, str)]) -> list[str]:
    return sorted(["{} = {}".format(import_path, path) for import_path, path in named_paths])

def _equal_test(ctx: AnalysisContext, expected: list[str], actual: list[str]) -> list[Provider]:
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [
                ctx.attrs._assertions[RunInfo],
                "equal",
                ctx.actions.write("expected.txt", expected),
                ctx.actions.write("actual.txt", actual),
            ],
            run_from_project_root = True,
        ),
    ]
