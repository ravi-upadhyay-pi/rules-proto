load("@rules_blood//rules:defs.bzl", "blood_binary", "blood_lint", "blood_test")
load("//rules:defs.bzl", "proto_library")
load(":starlark_core_test.bzl", "check_starlark_core")
load(
    ":test_rules.bzl",
    "archive",
    "compile_test",
    "descriptor_files_test",
    "descriptor_set_test",
    "direct_sources_error_test",
    "empty_descriptor_set_test",
    "proto_sources_test",
    "proto_subtargets",
    "starlark_purity_test",
    "transitive_descriptor_sets_test",
)

check_starlark_core()

proto_library(
    name = "base",
    srcs = ["base.proto"],
)

proto_library(
    name = "left",
    srcs = ["left.proto"],
    deps = [":base"],
)

proto_library(
    name = "right",
    srcs = ["right.proto"],
    deps = [":base"],
)

proto_library(
    name = "top",
    srcs = ["top.proto"],
    deps = [
        ":left",
        ":right",
    ],
)

archive(
    name = "archive",
    srcs = ["base.proto"],
)

proto_library(
    name = "archived",
    srcs = {"example/v1/archived.proto": ":archive[base.proto]"},
)

proto_library(
    name = "base_again",
    srcs = ["base.proto"],
)

# Groups targets without files of its own. `:base` and `:base_again` provide the same file, which is allowed.
proto_library(
    name = "umbrella",
    deps = [
        ":base_again",
        ":top",
    ],
)

proto_sources_test(
    name = "list_srcs_use_package_import_path_test",
    expected = {"tests/base.proto": "base.proto"},
    target = ":base",
)

proto_sources_test(
    name = "dict_srcs_keep_exact_import_path_test",
    expected = {"example/v1/archived.proto": "base.proto"},
    target = ":archived",
)

proto_sources_test(
    name = "direct_sources_exclude_deps_test",
    expected = {"tests/top.proto": "top.proto"},
    target = ":top",
)

proto_sources_test(
    name = "transitive_sources_include_diamond_once_test",
    expected = {
        "tests/base.proto": "base.proto",
        "tests/left.proto": "left.proto",
        "tests/right.proto": "right.proto",
        "tests/top.proto": "top.proto",
    },
    target = ":top",
    transitive = True,
)

descriptor_set_test(
    name = "descriptor_set_is_not_empty_test",
    target = ":top",
)

descriptor_files_test(
    name = "top_descriptor_set_contains_only_top_test",
    expected = ["tests/top.proto"],
    target = ":top",
)

empty_descriptor_set_test(
    name = "umbrella_descriptor_set_is_empty_test",
    target = ":umbrella",
)

transitive_descriptor_sets_test(
    name = "transitive_descriptor_sets_include_diamond_once_test",
    expected = [
        "base.desc",
        "left.desc",
        "right.desc",
        "top.desc",
    ],
    target = ":top",
)

transitive_descriptor_sets_test(
    name = "transitive_descriptor_sets_without_srcs_include_deps_test",
    expected = [
        "base.desc",
        "base_again.desc",
        "left.desc",
        "right.desc",
        "top.desc",
        "umbrella.desc",
    ],
    target = ":umbrella",
)

# Has the import path of `base.proto` but different contents.
proto_library(
    name = "other_base",
    srcs = {"tests/base.proto": "fixtures/other_base.proto"},
)

compile_test(
    name = "compile_valid_sources_succeeds_test",
    srcs = ["fixtures/base_and_left.proto"],
    deps = [
        ":base",
        ":left",
    ],
)

compile_test(
    name = "compile_syntax_error_fails_test",
    srcs = ["fixtures/syntax_error.proto"],
    expected_error = "syntax_error.proto:6:17: Expected field number.",
)

compile_test(
    name = "compile_missing_dep_fails_test",
    srcs = ["left.proto"],
    expected_error = 'Import "tests/base.proto" was not found',
)

compile_test(
    name = "compile_missing_well_known_dep_fails_test",
    srcs = ["fixtures/well_known_import.proto"],
    expected_error = 'Import "google/protobuf/timestamp.proto" was not found',
)

compile_test(
    name = "compile_transitive_only_dep_fails_test",
    srcs = ["fixtures/base_and_left.proto"],
    expected_error = "missing direct dep for import 'tests/base.proto'",
    deps = [":left"],
)

compile_test(
    name = "compile_unused_dep_fails_test",
    srcs = ["right.proto"],
    expected_error = "unused dep //tests:left: none of [tests/left.proto] are imported",
    deps = [
        ":base",
        ":left",
    ],
)

compile_test(
    name = "compile_conflict_between_deps_fails_test",
    expected_error = "conflicting import path 'tests/base.proto'",
    deps = [
        ":base",
        ":other_base",
    ],
)

compile_test(
    name = "compile_conflict_with_transitive_dep_fails_test",
    srcs = {
        "tests/base.proto": "fixtures/other_base.proto",
        "tests/base_and_left.proto": "fixtures/base_and_left.proto",
    },
    expected_error = "conflicting import path 'tests/base.proto'",
    deps = [":left"],
)

compile_test(
    name = "compile_duplicate_identical_deps_succeeds_test",
    srcs = ["fixtures/duplicate_dep_user.proto"],
    deps = [
        ":base",
        ":base_again",
    ],
)

compile_test(
    name = "compile_umbrella_dep_fails_test",
    srcs = ["fixtures/base_and_left.proto"],
    expected_error = "provides no direct sources",
    deps = [":umbrella"],
)

compile_test(
    name = "compile_sibling_imports_succeed_test",
    srcs = {
        "tests/sibling_a.proto": "fixtures/sibling_a.proto",
        "tests/sibling_b.proto": "fixtures/sibling_b.proto",
    },
)

compile_test(
    name = "compile_dash_prefixed_import_path_succeeds_test",
    srcs = {"-dashed.proto": "base.proto"},
)

compile_test(
    name = "compile_at_prefixed_import_path_succeeds_test",
    srcs = {"@at.proto": "base.proto"},
)

proto_subtargets(
    name = "proto_bundle",
    deps = {
        "base": ":base",
        "left": ":left",
    },
)

compile_test(
    name = "compile_subtarget_deps_succeeds_test",
    srcs = ["fixtures/base_and_left.proto"],
    deps = [
        ":proto_bundle[base]",
        ":proto_bundle[left]",
    ],
)

compile_test(
    name = "compile_unused_subtarget_dep_fails_test",
    srcs = ["right.proto"],
    expected_error = "unused dep //tests:proto_bundle[left]: none of [tests/left.proto] are imported",
    deps = [
        ":proto_bundle[base]",
        ":proto_bundle[left]",
    ],
)

export_file(
    name = "base_copy",
    src = "base.proto",
)

direct_sources_error_test(
    name = "list_srcs_with_same_import_path_are_rejected_test",
    srcs = [
        "base.proto",
        ":base_copy",
    ],
    expected = "two files in `srcs` have the import path `tests/base.proto`",
)

_ASSERTIONS_CAPS = [
    "Env",
    "Fs",
    "Process",
    "Stdio",
]

blood_binary(
    name = "assertions",
    srcs = ["assertions.blood"],
    caps = _ASSERTIONS_CAPS,
    deps = ["//tools:descriptor"],
)

blood_test(
    name = "assertions_unit_test",
    package_name = "assertions",
    srcs = [
        "assertions.blood",
        "assertions_tests.blood",
    ],
    deps = ["//tools:descriptor"],
)

blood_lint(
    name = "assertions_lint_test",
    caps = _ASSERTIONS_CAPS,
    dead = True,
    entries = ["assertions.main"],
    package_name = "assertions",
    srcs = ["assertions.blood"],
    deps = ["//tools:descriptor"],
)

starlark_purity_test(
    name = "starlark_purity_test",
    starlark_rules = "//starlark:rules",
    weld_rules = "//rules:rules",
)
