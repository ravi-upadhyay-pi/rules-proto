"""The `protoc` compiler used by `proto_library`, downloaded from its official release by default."""

load(
    "//starlark:toolchain.bzl",
    "DEFAULT_PROTOC_VERSION",
    "PROTOC_RELPATH",
    "protoc_download_url",
    "resolve_protoc_platform",
    "resolve_protoc_sha256",
    "validate_toolchain_target",
)

ProtoToolchainInfo = provider(
    doc = "The `protoc` compiler and its version.",
    fields = {
        "protoc": provider_field(RunInfo),
        "version": provider_field(str),
    },
)

def proto_toolchain_dep():
    """Returns the toolchain attribute for rules that run `protoc`.
    `[proto] toolchain` in the root `.buckconfig` can replace the default with a label that starts with a cell name.
    """
    configured = read_root_config("proto", "toolchain")
    if configured:
        error = validate_toolchain_target(configured)
        if error:
            # Buck2 would look up a label without a cell name in this repository, not in the project that configured it.
            fail(error)
    return attrs.toolchain_dep(
        default = configured or "//buck2:protoc",
        providers = [ProtoToolchainInfo],
    )

def proto_toolchain_download(name, platform = None, version = DEFAULT_PROTOC_VERSION, visibility = ["PUBLIC"]):
    """Declares a `proto_toolchain` from a `protoc` release, by default the one for this machine."""
    platform = platform or _host_platform(version)
    native.http_archive(
        name = name + "_archive",
        urls = [protoc_download_url(version, platform)],
        sha256 = resolve_protoc_sha256(version, platform),
        sub_targets = [PROTOC_RELPATH],
    )
    proto_toolchain(
        name = name,
        protoc = ":{}_archive[{}]".format(name, PROTOC_RELPATH),
        version = version,
        visibility = visibility,
    )

def _proto_toolchain_impl(ctx: AnalysisContext) -> list[Provider]:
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
    is_toolchain_rule = True,
)

def _host_platform(version = DEFAULT_PROTOC_VERSION) -> str:
    host = host_info()
    os_name = "linux" if host.os.is_linux else "macos" if host.os.is_macos else "unknown"
    arch = "x86_64" if host.arch.is_x86_64 else "arm64" if host.arch.is_aarch64 else "unknown"
    return resolve_protoc_platform(os_name, arch, version = version)
