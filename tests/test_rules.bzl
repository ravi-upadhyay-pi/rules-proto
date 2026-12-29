"""Test rules that inspect the `ProtoInfo` of `proto_library` targets."""

load("//proto:defs.bzl", "ProtoInfo")

def _proto_sources_test_impl(ctx: AnalysisContext) -> list[Provider]:
    info = ctx.attrs.target[ProtoInfo]
    sources = list(info.transitive_sources.traverse()) if ctx.attrs.transitive else [info.direct_sources]
    return _diff_test(
        ctx,
        expected = _manifest(ctx.attrs.expected.items()),
        actual = _manifest([(path, src.short_path) for named in sources for path, src in named.items()]),
    )

proto_sources_test = rule(
    doc = "Passes when `target` provides exactly the `expected` files, given as a dict from import path to file path.",
    impl = _proto_sources_test_impl,
    attrs = {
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
            command = ["test", "-s", ctx.attrs.target[ProtoInfo].descriptor_set],
            run_from_project_root = True,
        ),
    ]

descriptor_set_test = rule(
    doc = "Passes when the descriptor set of `target` is not empty.",
    impl = _descriptor_set_test_impl,
    attrs = {"target": attrs.dep(providers = [ProtoInfo])},
)

def _transitive_descriptor_sets_test_impl(ctx: AnalysisContext) -> list[Provider]:
    descriptor_sets = ctx.attrs.target[ProtoInfo].transitive_descriptor_sets.traverse()
    return _diff_test(
        ctx,
        expected = sorted(ctx.attrs.expected),
        actual = sorted([descriptor_set.short_path for descriptor_set in descriptor_sets]),
    )

transitive_descriptor_sets_test = rule(
    doc = "Passes when `target` provides exactly the `expected` descriptor set files.",
    impl = _transitive_descriptor_sets_test_impl,
    attrs = {
        "expected": attrs.list(attrs.string()),
        "target": attrs.dep(providers = [ProtoInfo]),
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

def _manifest(named_paths: list[(str, str)]) -> list[str]:
    return sorted(["{} = {}".format(import_path, path) for import_path, path in named_paths])

def _diff_test(ctx: AnalysisContext, expected: list[str], actual: list[str]) -> list[Provider]:
    return [
        DefaultInfo(),
        ExternalRunnerTestInfo(
            type = "custom",
            command = [
                "diff",
                "-u",
                ctx.actions.write("expected.txt", expected),
                ctx.actions.write("actual.txt", actual),
            ],
            run_from_project_root = True,
        ),
    ]
