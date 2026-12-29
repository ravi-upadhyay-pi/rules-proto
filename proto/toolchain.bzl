"""The `protoc` compiler used by `proto_library`, downloaded from its official release by default."""

DEFAULT_PROTOC_VERSION = "31.1"

# SHA-256 of each release archive, keyed by version and by the platform name in the archive's file name.
PROTOC_CHECKSUMS = {
    "31.1": {
        "linux-aarch_64": "6c554de11cea04c56ebf8e45b54434019b1cd85223d4bbd25c282425e306ecc2",
        "linux-x86_64": "96553041f1a91ea0efee963cb16f462f5985b4d65365f3907414c360044d8065",
        "osx-aarch_64": "4aeea0a34b0992847b03a8489a8dbedf3746de01109b74cc2ce9b6888a901ed9",
    },
}

ProtoToolchainInfo = provider(
    doc = "The `protoc` compiler and its version.",
    fields = {
        "protoc": provider_field(RunInfo),
        "version": provider_field(str),
    },
)

def proto_toolchain_dep():
    """Returns the toolchain attribute for rules that run `protoc`.

    Defaults to `//proto:protoc`, or the target named by `[proto] toolchain` in the root `.buckconfig`.
    """
    return attrs.toolchain_dep(
        default = read_root_config("proto", "toolchain") or "//proto:protoc",
        providers = [ProtoToolchainInfo],
    )

def proto_toolchain_download(name, platform = None, version = DEFAULT_PROTOC_VERSION, visibility = ["PUBLIC"]):
    """Declares a `proto_toolchain` from a `protoc` release, by default the one for this machine."""
    platform = platform or _host_platform()
    checksums = PROTOC_CHECKSUMS.get(version)
    if not checksums:
        fail("Unsupported protoc version {!r}; known versions: {}".format(version, PROTOC_CHECKSUMS.keys()))
    if platform not in checksums:
        fail("Unsupported protoc platform {!r}; known platforms: {}".format(platform, checksums.keys()))
    native.http_archive(
        name = name + "_archive",
        urls = ["https://github.com/protocolbuffers/protobuf/releases/download/v{0}/protoc-{0}-{1}.zip".format(version, platform)],
        sha256 = checksums[platform],
        sub_targets = ["bin/protoc"],
    )
    proto_toolchain(
        name = name,
        protoc = ":{}_archive[bin/protoc]".format(name),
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
        "protoc": attrs.source(),
        "version": attrs.string(),
    },
    is_toolchain_rule = True,
)

def _host_platform() -> str:
    host = host_info()
    os = "linux" if host.os.is_linux else "osx" if host.os.is_macos else "unknown"
    cpu = "x86_64" if host.arch.is_x86_64 else "aarch_64" if host.arch.is_aarch64 else "unknown"
    return "{}-{}".format(os, cpu)
