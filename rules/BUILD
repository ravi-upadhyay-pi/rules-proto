load(":toolchain.bzl", "proto_toolchain_download")

# Default `protoc` archive and toolchain, downloaded only when a `proto_library` is built.
proto_toolchain_download(name = "protoc")

filegroup(
    name = "rules",
    srcs = glob(["*.bzl"]),
    visibility = ["//tests/..."],
)
