load("@rules_blood//rules:defs.bzl", "blood_binary", "blood_library", "blood_lint", "blood_test")

_CAPS = [
    "Env",
    "Fs",
    "Process",
    "Stdio",
]

blood_library(
    name = "descriptor",
    package_name = "descriptor",
    srcs = ["descriptor.blood"],
    visibility = ["//tests:all"],
)

blood_lint(
    name = "descriptor_lint_test",
    dead = True,
    entries = [
        "descriptor.parse_descriptor_set",
        "descriptor.length_delimited_fields",
        "descriptor.read_varint",
    ],
    package_name = "descriptor",
    srcs = ["descriptor.blood"],
)

blood_binary(
    name = "compile_proto",
    srcs = ["compile_proto.blood"],
    caps = _CAPS,
    release = True,
    visibility = ["PUBLIC"],
    deps = [":descriptor"],
)

blood_test(
    name = "compile_proto_unit_test",
    package_name = "compile_proto",
    srcs = [
        "compile_proto.blood",
        "compile_proto_tests.blood",
    ],
    deps = [
        ":descriptor",
        "@rules_blood//pkgs:verify",
    ],
)

blood_lint(
    name = "compile_proto_lint_test",
    caps = _CAPS,
    dead = True,
    entries = ["compile_proto.main"],
    package_name = "compile_proto",
    srcs = ["compile_proto.blood"],
    deps = [":descriptor"],
)
