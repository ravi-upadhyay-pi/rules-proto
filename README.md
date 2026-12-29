# rules-proto

Buck2 rules for checking `.proto` files and sharing them between targets, whichever language or code generator uses them.

## Setup

Add this repository and [`rules-blood`](https://github.com/ravi-upadhyay-pi/rules-blood), which builds its helper program, as external cells in your root `.buckconfig`:

```ini
[cells]
rules_blood = rules_blood
rules_proto = rules_proto

[external_cells]
rules_blood = git
rules_proto = git

[external_cell_rules_blood]
git_origin = https://github.com/ravi-upadhyay-pi/rules-blood.git
commit_hash = <commit>

[external_cell_rules_proto]
git_origin = https://github.com/ravi-upadhyay-pi/rules-proto.git
commit_hash = <commit>
```

For `rules_blood`, use the commit in this repository's `.buckconfig`, or a newer one.

Building the first `proto_library` downloads two tools for Linux (x86-64, arm64) or macOS (arm64):

- `protoc` 31.1, which compiles the files.
- [Blood](https://github.com/anomalyco/blood), from the toolchain in `rules_blood`. It builds the small program that runs `protoc` and checks `deps`.

Clang 16 or newer is the only tool you need to install. Blood uses it to link that program. The [`rules-blood` README](https://github.com/ravi-upadhyay-pi/rules-blood#what-you-need-installed) explains how to choose a specific Clang or a different Blood compiler; both settings apply here too.

To use a different `protoc`, declare a toolchain and name it in your root `.buckconfig`:

```starlark
# toolchains/BUCK, in a project whose root cell is named `root`
load("@rules_proto//buck2:toolchain.bzl", "proto_toolchain")

proto_toolchain(
    name = "proto",
    protoc = "//tools:protoc",  # A source file or target that is the `protoc` executable.
    version = "31.1",
    visibility = ["PUBLIC"],
)
```

```ini
[proto]
toolchain = root//toolchains:proto
```

The label must start with a cell name. Without one, as in `//toolchains:proto`, the build stops with an error.

## `proto_library`

```starlark
# api/BUCK
load("@rules_proto//buck2:defs.bzl", "proto_library")

proto_library(
    name = "user_proto",
    srcs = ["user.proto"],  # import "api/user.proto";
)

proto_library(
    name = "account_proto",
    srcs = ["account.proto"],
    deps = [":user_proto"],
)
```

| Attribute | Meaning |
|---|---|
| `srcs` | `.proto` files, as a list or a dict. |
| `deps` | `proto_library` targets that `srcs` import directly. |

A list imports each file as `<package>/<file>`, or `<file>` in the root package. Use a dict to choose the exact import path, for example for files from a downloaded archive:

```starlark
proto_library(
    name = "semver_proto",
    srcs = {
        "build/bazel/semver/semver.proto": ":remote_apis[build/bazel/semver/semver.proto]",
    },
)
```

Building a `proto_library` compiles its files with `protoc`. Its default output is the compiled `FileDescriptorSet`, `<name>.desc`. The build fails if:

- a file has a syntax or type error;
- a file imports something that no direct dependency provides, including well-known types such as `google/protobuf/timestamp.proto`;
- none of a dependency's files are imported;
- two different files, in the target or its transitive `deps`, have the same import path.

A `proto_library` without `srcs` groups other targets for a code generator. Other libraries should depend on the targets they import, not on the group.

## `ProtoInfo`

Rules that read `.proto` files, such as code generators, get them from the `ProtoInfo` provider:

| Field | Meaning |
|---|---|
| `descriptor_set` | Compiled `FileDescriptorSet` for the target's own `srcs`, with comments and all options. Empty if there are none. |
| `transitive_descriptor_sets` | Transitive set of descriptor sets, for the target and all its `deps`. |
| `direct_sources` | Dict from import path to file, for the target's own `srcs`. |
| `transitive_sources` | Transitive set of those dicts, for the target and all its `deps`. Multiple targets may provide the same import path with identical contents, so generators should deduplicate/merge entries. |

```starlark
load("@rules_proto//buck2:defs.bzl", "ProtoInfo")

def _generate_impl(ctx):
    for sources in ctx.attrs.proto[ProtoInfo].transitive_sources.traverse():
        for import_path, file in sources.items():
            ...
```

## Layout

- `starlark/` — build-system-agnostic pure Starlark helpers (toolchain pins, download URLs, import-path mapping, and `compile_proto` request/arg builders).
- `buck2/` — thin Buck2 adapter exposing `proto_library`, `ProtoInfo`, `proto_toolchain`, and the default `//buck2:protoc` download.
- `tools/` — Blood helper that invokes `protoc` and validates imports, `deps`, and descriptor conflicts.

## Development

```sh
buck2 build //...
buck2 test //...
```
