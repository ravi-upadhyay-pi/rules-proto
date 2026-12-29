"""Buck2 rule and provider for sharing `.proto` files between targets."""

load("@prelude//:paths.bzl", "paths")

# Each value maps import paths to the `.proto` files of one `proto_library`.
ProtoSources = transitive_set()

ProtoInfo = provider(
    doc = "The `.proto` files of a target, keyed by the path that `import` statements use.",
    fields = {
        "direct_sources": provider_field(dict[str, Artifact]),
        "transitive_sources": provider_field(ProtoSources),
    },
)

def _proto_library_impl(ctx: AnalysisContext) -> list[Provider]:
    srcs = ctx.attrs.srcs
    named_sources = srcs.items() if isinstance(srcs, dict) else [
        (paths.join(ctx.label.package, src.short_path), src)
        for src in srcs
    ]
    direct_sources = dict(named_sources)
    transitive_sources = ctx.actions.tset(
        ProtoSources,
        value = direct_sources,
        children = [dep[ProtoInfo].transitive_sources for dep in ctx.attrs.deps],
    )
    conflict = find_import_path_conflict(named_sources + [
        named_source
        for sources in transitive_sources.traverse()
        for named_source in sources.items()
    ])
    if conflict:
        fail("{}: {}".format(ctx.label.raw_target(), conflict))
    return [
        DefaultInfo(default_outputs = direct_sources.values()),
        ProtoInfo(direct_sources = direct_sources, transitive_sources = transitive_sources),
    ]

proto_library = rule(
    doc = "Groups `.proto` files under their import paths. Fails if two different files, here or in `deps`, share an import path.",
    impl = _proto_library_impl,
    attrs = {
        "deps": attrs.list(attrs.dep(providers = [ProtoInfo]), default = [], doc = "`proto_library` targets that `srcs` import."),
        "srcs": attrs.named_set(attrs.source(), default = [], doc = "A list, imported as `<package>/<file>`, or a dict from exact import path to file."),
    },
)

def find_import_path_conflict(named_sources: list[(str, Artifact)]) -> str | None:
    """Describes the first import path given to two different files, or returns `None`."""
    artifacts = {}
    for import_path, artifact in named_sources:
        existing = artifacts.setdefault(import_path, artifact)
        if existing != artifact:
            return "import path `{}` is claimed by both {} and {}".format(import_path, existing, artifact)
    return None
