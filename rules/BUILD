load(":toolchain.weld", tc)

http_archive(
    name: "protoc_archive",
    urls: select({
        "@weld//platforms:linux_arm64": [tc.protoc_download_url(tc.DEFAULT_PROTOC_VERSION, "linux-aarch_64")],
        "@weld//platforms:linux_x86_64": [tc.protoc_download_url(tc.DEFAULT_PROTOC_VERSION, "linux-x86_64")],
        "@weld//platforms:macos_arm64": [tc.protoc_download_url(tc.DEFAULT_PROTOC_VERSION, "osx-aarch_64")],
    }),
    sha256: select({
        "@weld//platforms:linux_arm64": tc.protoc_sha256(tc.DEFAULT_PROTOC_VERSION, "linux-aarch_64"),
        "@weld//platforms:linux_x86_64": tc.protoc_sha256(tc.DEFAULT_PROTOC_VERSION, "linux-x86_64"),
        "@weld//platforms:macos_arm64": tc.protoc_sha256(tc.DEFAULT_PROTOC_VERSION, "osx-aarch_64"),
    }),
    sub_targets: { protoc: tc.PROTOC_RELPATH },
    visibility: ["PUBLIC"],
)

tc.proto_toolchain(
    name: "protoc",
    protoc: ":protoc_archive[protoc]",
    version: tc.DEFAULT_PROTOC_VERSION,
    visibility: ["PUBLIC"],
)
