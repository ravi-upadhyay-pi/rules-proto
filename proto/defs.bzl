"""Buck2 rule and provider for checking `.proto` files and sharing them between targets."""

load("@prelude//:paths.bzl", "paths")
load(":toolchain.bzl", "ProtoToolchainInfo", "proto_toolchain_dep")

# Each value maps import paths to the `.proto` files of one `proto_library`.
ProtoSources = transitive_set()

def _descriptor_set_path(descriptor_set: Artifact) -> Artifact:
    return descriptor_set

# Each value is the `descriptor_set` of one `proto_library`.
ProtoDescriptorSets = transitive_set(json_projections = {"paths": _descriptor_set_path})

ProtoInfo = provider(
    doc = "The `.proto` files of a target, keyed by the path that `import` statements use, and their compiled descriptors.",
    fields = {
        # `FileDescriptorSet` for `direct_sources` only, with comments and all options. Empty when there are no sources.
        "descriptor_set": provider_field(Artifact),
        "direct_sources": provider_field(dict[str, Artifact]),
        "transitive_descriptor_sets": provider_field(ProtoDescriptorSets),
        "transitive_sources": provider_field(ProtoSources),
    },
)

def _proto_library_impl(ctx: AnalysisContext) -> list[Provider]:
    srcs = ctx.attrs.srcs
    direct_sources = srcs if isinstance(srcs, dict) else {
        paths.join(ctx.label.package, src.short_path): src
        for src in srcs
    }
    if len(direct_sources) != len(srcs):
        fail("{}: two files in `srcs` have the same import path".format(ctx.label.raw_target()))
    deps = [dep[ProtoInfo] for dep in ctx.attrs.deps]
    dep_descriptor_sets = ctx.actions.tset(
        ProtoDescriptorSets,
        children = [dep.transitive_descriptor_sets for dep in deps],
    )
    descriptor_set = _compile_descriptor_set(ctx, direct_sources, dep_descriptor_sets)
    return [
        DefaultInfo(default_output = descriptor_set),
        ProtoInfo(
            descriptor_set = descriptor_set,
            direct_sources = direct_sources,
            transitive_descriptor_sets = ctx.actions.tset(
                ProtoDescriptorSets,
                value = descriptor_set,
                children = [dep_descriptor_sets],
            ),
            transitive_sources = ctx.actions.tset(
                ProtoSources,
                value = direct_sources,
                children = [dep.transitive_sources for dep in deps],
            ),
        ),
    ]

proto_library = rule(
    doc = "Compiles `.proto` files under their import paths. Fails on invalid files, on `deps` that do not match the imports, and if two different files share an import path.",
    impl = _proto_library_impl,
    attrs = {
        "deps": attrs.list(attrs.dep(providers = [ProtoInfo]), default = [], doc = "`proto_library` targets that `srcs` import directly."),
        "srcs": attrs.named_set(attrs.source(), default = [], doc = "A list, imported as `<package>/<file>`, or a dict from exact import path to file."),
        "_compile_proto": attrs.source(default = "//proto:compile_proto.py"),
        "_proto_toolchain": proto_toolchain_dep(),
    },
)

def _compile_descriptor_set(
        ctx: AnalysisContext,
        direct_sources: dict[str, Artifact],
        dep_descriptor_sets: ProtoDescriptorSets) -> Artifact:
    descriptor_set = ctx.actions.declare_output(ctx.label.name + ".desc")
    request = ctx.actions.write_json(
        "compile_proto.json",
        {
            "dep_descriptor_sets": dep_descriptor_sets.project_as_json("paths"),
            "deps": {
                str(dep.label.raw_target()): dep[ProtoInfo].direct_sources.keys()
                for dep in ctx.attrs.deps
            },
            "import_paths": direct_sources.keys(),
            "proto_path": ctx.actions.symlinked_dir("sources", direct_sources),
        },
        with_inputs = True,
    )
    ctx.actions.run(
        cmd_args(
            ctx.attrs._compile_proto,
            request,
            descriptor_set.as_output(),
            ctx.attrs._proto_toolchain[ProtoToolchainInfo].protoc,
        ),
        category = "protoc",
    )
    return descriptor_set
