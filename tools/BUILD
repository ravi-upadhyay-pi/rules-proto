load("@rules_blood//rules:defs.weld", blood)

const CAPS = [
    "Env",
    "Fs",
    "Process",
    "Stdio",
]

blood.blood_library(
    name: "descriptor",
    package_name: "descriptor",
    srcs: ["descriptor.blood"],
    visibility: ["//tests:all"],
)

blood.blood_lint(
    name: "descriptor_lint_test",
    dead: true,
    entries: [
        "descriptor.collect_source_set",
        "descriptor.length_delimited_fields",
        "descriptor.parse_descriptor_set",
        "descriptor.read_varint",
        "descriptor.resolve_import_path",
        "descriptor.validate_import_path",
    ],
    package_name: "descriptor",
    srcs: ["descriptor.blood"],
)

blood.blood_binary(
    name: "compile_proto",
    srcs: ["compile_proto.blood"],
    caps: CAPS,
    release: true,
    visibility: ["PUBLIC"],
    deps: [":descriptor"],
)

blood.blood_test(
    name: "compile_proto_unit_test",
    package_name: "compile_proto",
    srcs: [
        "compile_proto.blood",
        "compile_proto_tests.blood",
    ],
    deps: [
        ":descriptor",
        "@rules_blood//pkgs:verify",
    ],
)

blood.blood_lint(
    name: "compile_proto_lint_test",
    caps: CAPS,
    dead: true,
    entries: ["compile_proto.main"],
    package_name: "compile_proto",
    srcs: ["compile_proto.blood"],
    deps: [":descriptor"],
)
