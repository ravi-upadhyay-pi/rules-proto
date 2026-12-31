"""Build-system-agnostic protoc version pins, download URLs, and platform helpers."""

DEFAULT_PROTOC_VERSION = "31.1"
DEFAULT_PROTOC_REPO = "protocolbuffers/protobuf"
PROTOC_RELPATH = "bin/protoc"

# Release metadata keyed by version and archive platform name (single source of truth).
PROTOC_RELEASES = {
    "31.1": {
        "linux-aarch_64": {
            "os": "linux",
            "cpu": "arm64",
            "sha256": "6c554de11cea04c56ebf8e45b54434019b1cd85223d4bbd25c282425e306ecc2",
        },
        "linux-x86_64": {
            "os": "linux",
            "cpu": "x86_64",
            "sha256": "96553041f1a91ea0efee963cb16f462f5985b4d65365f3907414c360044d8065",
        },
        "osx-aarch_64": {
            "os": "macos",
            "cpu": "arm64",
            "sha256": "4aeea0a34b0992847b03a8489a8dbedf3746de01109b74cc2ce9b6888a901ed9",
        },
    },
}

def protoc_download_url(version, platform):
    """Returns the GitHub release download URL for `version` and `platform`."""
    return "https://github.com/{}/releases/download/v{}/{}".format(DEFAULT_PROTOC_REPO, version, protoc_archive_name(version, platform))

def protoc_archive_name(version, platform):
    """Returns the release archive file name for `version` and `platform`."""
    return "protoc-{}-{}.zip".format(version, platform)

def resolve_protoc_sha256(version, platform):
    """Returns the verified SHA-256 digest for `version` and `platform`, failing if unknown."""
    releases = resolve_protoc_releases(version)
    if platform not in releases:
        fail("Unsupported protoc platform {}; known platforms: {}".format(repr(platform), sorted(releases.keys())))
    return releases[platform]["sha256"]

def resolve_protoc_platform(os_name, arch, version = DEFAULT_PROTOC_VERSION):
    """Maps normalized host OS and CPU names to the release archive platform string."""
    norm_os = "macos" if os_name == "osx" else os_name
    norm_cpu = "arm64" if arch == "aarch64" else arch
    for platform, spec in resolve_protoc_releases(version).items():
        if spec["os"] == norm_os and spec["cpu"] == norm_cpu:
            return platform
    return "{}-{}".format(os_name, arch)

def resolve_protoc_releases(version):
    """Returns the platform release map for `version`, failing if unknown."""
    releases = PROTOC_RELEASES.get(version)
    if not releases:
        fail("Unsupported protoc version {}; known versions: {}".format(repr(version), sorted(PROTOC_RELEASES.keys())))
    return releases

def validate_toolchain_target(label):
    """Returns an error string when `label` omits a valid `@repo//` (or `@//`) prefix or target after `//`, else `None`."""
    sep = label.find("//")
    if not label.startswith("@") or sep < 1:
        return "`config[\"proto\"][\"toolchain\"]` must start with a repository prefix, as in `@root//toolchains:proto` or `@//toolchains:proto`, but it is `{}`".format(label)
    repo = label[1:sep]
    if "@" in repo or "/" in repo or _has_whitespace(repo) or label[sep + 2:] == "":
        return "`config[\"proto\"][\"toolchain\"]` must start with a repository prefix, as in `@root//toolchains:proto` or `@//toolchains:proto`, but it is `{}`".format(label)
    return None

def _has_whitespace(text):
    for ch in (" ", "\t", "\n", "\r"):
        if ch in text:
            return True
    return False
