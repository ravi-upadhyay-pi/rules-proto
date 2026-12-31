"""The `protoc` compiler used by `proto_library`, downloaded from its official release by default."""

load(
    "//starlark:toolchain.bzl",
    "DEFAULT_PROTOC_VERSION",
    "PROTOC_RELPATH",
    "protoc_download_url",
    "resolve_protoc_sha256",
    "validate_toolchain_target",
)

# Maps release archive platform names to Weld built-in platform config settings.
PROTOC_PLATFORM_CONSTRAINTS = {
    "linux-aarch_64": "@weld//platforms:linux_arm64",
    "linux-x86_64": "@weld//platforms:linux_x86_64",
    "osx-aarch_64": "@weld//platforms:macos_arm64",
}

ProtoToolchainInfo = provider(
    doc = "The `protoc` compiler and its version.",
    fields = {
        "protoc": provider_field(doc = "`RunInfo` invoking the `protoc` executable."),
        "version": provider_field(doc = "Release version string."),
    },
)

def proto_toolchain_dep():
    """Returns the toolchain attribute for rules that run `protoc`.
    `config = {"proto": {"toolchain": ...}}` in the root `WELD` can replace the default with a repo-qualified label.
    """
    configured = read_root_config("proto", "toolchain", "")
    if configured:
        error = validate_toolchain_target(configured)
        if error:
            # Weld resolves a bare `//...` label in each target's owning repository, not the root project.
            fail(error)
    return attrs.toolchain_dep(
        default = configured or "@rules_proto//rules:protoc",
        providers = [ProtoToolchainInfo],
    )

def proto_toolchain_download(name, platform = None, version = DEFAULT_PROTOC_VERSION, visibility = ["PUBLIC"]):
    """Declares a `proto_toolchain` from a `protoc` release, selecting the target platform by default."""
    archive_name = name + "_archive"
    native.http_archive(
        name = archive_name,
        sha256 = _protoc_archive_sha256(version, platform),
        sub_targets = [PROTOC_RELPATH],
        urls = _protoc_archive_urls(version, platform),
    )
    proto_toolchain(
        name = name,
        protoc = ":{}[{}]".format(archive_name, PROTOC_RELPATH),
        version = version,
        visibility = visibility,
    )

def _proto_toolchain_impl(ctx):
    # `protoc` silently falls back to `.proto` files installed next to it, which would hide missing `deps`.
    protoc = ctx.actions.copy_file("protoc", ctx.attrs.protoc)
    return [
        DefaultInfo(default_output = protoc),
        ProtoToolchainInfo(protoc = RunInfo(args = cmd_args(protoc)), version = ctx.attrs.version),
    ]

proto_toolchain = rule(
    doc = "Provides a self-contained `protoc` executable to `proto_library`.",
    impl = _proto_toolchain_impl,
    attrs = {
        "protoc": attrs.source(doc = "The `protoc` executable, as a source file or a target that produces it."),
        "version": attrs.string(doc = "Release version of `protoc`, such as `31.1`."),
    },
    is_toolchain = True,
)

def _protoc_archive_urls(version = DEFAULT_PROTOC_VERSION, platform = None):
    if platform != None:
        return [protoc_download_url(version, platform)]
    return _platform_select(version, lambda selected_version, selected_platform: [protoc_download_url(selected_version, selected_platform)])

def _protoc_archive_sha256(version = DEFAULT_PROTOC_VERSION, platform = None):
    if platform != None:
        return resolve_protoc_sha256(version, platform)
    return _platform_select(version, resolve_protoc_sha256)

def _platform_select(version, value_fn):
    return select({
        constraint: value_fn(version, platform)
        for platform, constraint in PROTOC_PLATFORM_CONSTRAINTS.items()
    })
