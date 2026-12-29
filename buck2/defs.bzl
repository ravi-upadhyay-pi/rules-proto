"""Buck2 rule and provider for checking `.proto` files and sharing them between targets."""

load(
    "//starlark:proto.bzl",
    "compile_proto_args",
    "compile_proto_request",
    _collect_direct_sources = "collect_direct_sources",
)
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
    direct_sources, error = collect_direct_sources(ctx.label.package, ctx.attrs.srcs)
    if error:
        fail("{}: {}".format(ctx.label.raw_target(), error))
    descriptor_set = ctx.actions.declare_output(ctx.label.name + ".desc")
    ctx.actions.run(compile_proto_command(ctx, direct_sources, descriptor_set.as_output()), category = "protoc")
    deps = [dep[ProtoInfo] for dep in ctx.attrs.deps]
    return [
        DefaultInfo(default_output = descriptor_set),
        ProtoInfo(
            descriptor_set = descriptor_set,
            direct_sources = direct_sources,
            transitive_descriptor_sets = ctx.actions.tset(
                ProtoDescriptorSets,
                value = descriptor_set,
                children = [dep.transitive_descriptor_sets for dep in deps],
            ),
            transitive_sources = ctx.actions.tset(
                ProtoSources,
                value = direct_sources,
                children = [dep.transitive_sources for dep in deps],
            ),
        ),
    ]

def proto_library_attrs() -> dict[str, Attr]:
    """Returns the attributes that `compile_proto_command` reads from its rule."""
    return {
        "deps": attrs.list(attrs.dep(providers = [ProtoInfo]), default = [], doc = "`proto_library` targets that `srcs` import directly."),
        "srcs": attrs.named_set(attrs.source(), default = [], doc = "A list, imported as `<package>/<file>`, or a dict from exact import path to file."),
        "_compile_proto": attrs.exec_dep(providers = [RunInfo], default = "//tools:compile_proto"),
        "_proto_toolchain": proto_toolchain_dep(),
    }

proto_library = rule(
    doc = "Compiles `.proto` files under their import paths. Fails on invalid files, on `deps` that do not match the imports, and if two different files share an import path.",
    impl = _proto_library_impl,
    attrs = proto_library_attrs(),
)

def collect_direct_sources(package: str, srcs: list[Artifact] | dict[str, Artifact]) -> (dict[str, Artifact], str | None):
    """Returns `srcs` keyed by import path, and an error if two of them have the same one."""
    if type(srcs) == "dict":
        return _collect_direct_sources(package, srcs)
    return _collect_direct_sources(package, [(src.short_path, src) for src in srcs])

def _dep_label(label: Label) -> str:
    return str(label.raw_target()) + "".join(["[{}]".format(sub) for sub in label.sub_target or []])

def compile_proto_command(ctx: AnalysisContext, direct_sources: dict[str, Artifact], output: OutputArtifact | str) -> cmd_args:
    """Returns the command that checks `direct_sources` against `deps` and writes their descriptor set to `output`."""
    dep_descriptor_sets = ctx.actions.tset(
        ProtoDescriptorSets,
        children = [dep[ProtoInfo].transitive_descriptor_sets for dep in ctx.attrs.deps],
    )
    request = ctx.actions.write_json(
        "compile_proto.json",
        compile_proto_request(
            dep_descriptor_sets.project_as_json("paths"),
            {
                _dep_label(dep.label): dep[ProtoInfo].direct_sources.keys()
                for dep in ctx.attrs.deps
            },
            direct_sources.keys(),
            ctx.actions.symlinked_dir("sources", direct_sources),
        ),
        with_inputs = True,
    )
    return cmd_args(*compile_proto_args(
        ctx.attrs._compile_proto[RunInfo],
        request,
        output,
        ctx.attrs._proto_toolchain[ProtoToolchainInfo].protoc,
    ))
