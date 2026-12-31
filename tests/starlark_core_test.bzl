"""Pure Starlark unit tests for `//starlark` helpers, run during package loading."""

load(
    "//starlark:proto.bzl",
    "collect_direct_sources",
    "compile_proto_args",
    "compile_proto_request",
    "join_import_path",
    "validate_import_path",
)
load(
    "//starlark:toolchain.bzl",
    "DEFAULT_PROTOC_REPO",
    "DEFAULT_PROTOC_VERSION",
    "PROTOC_RELEASES",
    "PROTOC_RELPATH",
    "protoc_archive_name",
    "protoc_download_url",
    "resolve_protoc_platform",
    "resolve_protoc_releases",
    "resolve_protoc_sha256",
    "validate_toolchain_target",
)

def check_starlark_core():
    """Executes all pure Starlark helper assertions."""
    _test_toolchain_helpers()
    _test_proto_helpers()

def _test_toolchain_helpers():
    _assert_eq(DEFAULT_PROTOC_VERSION, "31.1", "default_version")
    _assert_eq(PROTOC_RELPATH, "bin/protoc", "relpath")
    releases = resolve_protoc_releases("31.1")
    _assert_eq(releases, PROTOC_RELEASES["31.1"], "resolve_releases")
    _assert_eq(len(releases), 3, "release_count")
    _assert_eq(resolve_protoc_sha256("31.1", "linux-x86_64"), releases["linux-x86_64"]["sha256"], "sha256_linux_x86_64")
    _assert_eq(protoc_archive_name("31.1", "linux-x86_64"), "protoc-31.1-linux-x86_64.zip", "archive_name")
    _assert_eq(
        protoc_download_url("31.1", "linux-x86_64"),
        "https://github.com/{}/releases/download/v31.1/protoc-31.1-linux-x86_64.zip".format(DEFAULT_PROTOC_REPO),
        "download_url",
    )
    _assert_eq(resolve_protoc_platform("linux", "x86_64"), "linux-x86_64", "platform_linux_x86_64")
    _assert_eq(resolve_protoc_platform("linux", "aarch64"), "linux-aarch_64", "platform_linux_aarch64")
    _assert_eq(resolve_protoc_platform("linux", "arm64"), "linux-aarch_64", "platform_linux_arm64")
    _assert_eq(resolve_protoc_platform("macos", "aarch64"), "osx-aarch_64", "platform_macos_aarch64")
    _assert_eq(resolve_protoc_platform("osx", "arm64"), "osx-aarch_64", "platform_osx_arm64")
    _assert_eq(resolve_protoc_platform("windows", "x86_64"), "windows-x86_64", "platform_unknown_fallback")
    _assert_eq(validate_toolchain_target("@root//toolchains:proto"), None, "valid_at_toolchain_label")
    _assert_eq(validate_toolchain_target("@//toolchains:proto"), None, "valid_root_toolchain_label")
    for bad in ("//toolchains:proto", "root//toolchains:proto", " @root//toolchains:proto", "@foo bar//a:b", "@@foo//a:b", "@a/b//c:d", "@root//", "@//", ""):
        _assert_true(validate_toolchain_target(bad) != None, "reject_toolchain_label_{}".format(repr(bad)))

def _test_proto_helpers():
    _assert_eq(join_import_path("", "base.proto"), "base.proto", "join_root_package")
    _assert_eq(join_import_path("api/v1", "user.proto"), "api/v1/user.proto", "join_nested_package")
    _assert_eq(join_import_path("/api/v1/", "/user.proto"), "api/v1/user.proto", "join_trims_slashes")
    _assert_eq(join_import_path("api/v1", ""), "api/v1", "join_empty_rel_path")
    root_srcs, root_err = collect_direct_sources("", [("base.proto", "f1")])
    _assert_eq(root_err, None, "collect_root_no_err")
    _assert_eq(root_srcs, {"base.proto": "f1"}, "collect_root_srcs")
    list_srcs, list_err = collect_direct_sources("tests", [("a.proto", "f1"), ("sub/b.proto", "f2")])
    _assert_eq(list_err, None, "collect_list_no_err")
    _assert_eq(list_srcs, {"tests/a.proto": "f1", "tests/sub/b.proto": "f2"}, "collect_list_srcs")
    explicit = {"exact/path.proto": "f1"}
    dict_srcs, dict_err = collect_direct_sources("tests", explicit)
    _assert_eq(dict_err, None, "collect_dict_no_err")
    _assert_eq(dict_srcs, explicit, "collect_dict_srcs")
    dup_srcs, dup_err = collect_direct_sources("tests", [("base.proto", "f1"), ("base.proto", "f2")])
    _assert_eq(dup_srcs, {}, "collect_dup_empty_dict")
    _assert_eq(dup_err, "two files in `srcs` have the import path `tests/base.proto`", "collect_dup_err")
    for bad in ("", "/abs.proto", "../x.proto", "a//b.proto", "./a.proto", "a/./b.proto", "a\\b.proto"):
        _assert_true(validate_import_path(bad) != None, "reject_import_path_{}".format(repr(bad)))
        bad_dict, bad_dict_err = collect_direct_sources("tests", {bad: "f1"})
        _assert_eq(bad_dict, {}, "collect_bad_dict_empty_{}".format(repr(bad)))
        _assert_true(bad_dict_err != None, "collect_bad_dict_err_{}".format(repr(bad)))
    bad_list, bad_list_err = collect_direct_sources("tests", [("../escape.proto", "f1")])
    _assert_eq(bad_list, {}, "collect_bad_list_empty")
    _assert_true(bad_list_err != None, "collect_bad_list_err")
    for pkg in ("", "api/v1"):
        for bad_short in ("/abs.proto", "", "/"):
            bad_short_srcs, bad_short_err = collect_direct_sources(pkg, [(bad_short, "f1")])
            _assert_eq(bad_short_srcs, {}, "collect_bad_short_empty_{}_{}".format(repr(pkg), repr(bad_short)))
            _assert_true(bad_short_err != None, "collect_bad_short_err_{}_{}".format(repr(pkg), repr(bad_short)))
    request = compile_proto_request(["a.desc"], {"//:a": ["a.proto"]}, ["b.proto"], "sources")
    _assert_eq(
        request,
        {
            "dep_descriptor_sets": ["a.desc"],
            "deps": {"//:a": ["a.proto"]},
            "import_paths": ["b.proto"],
            "proto_path": "sources",
        },
        "compile_proto_request",
    )
    _assert_eq(compile_proto_args("tool", "req.json", "out.desc", "protoc"), ["tool", "req.json", "out.desc", "protoc"], "compile_proto_args")

def _assert_eq(got, want, label):
    if got != want:
        fail("{}: got {}, want {}".format(label, repr(got), repr(want)))

def _assert_true(cond, label):
    if not cond:
        fail("{}: expected True".format(label))
