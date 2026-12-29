# rules-proto

Buck2 rules for checking `.proto` files and sharing them between targets, whichever language or code generator uses them.

## Setup

Add this repository as an external cell in your `.buckconfig`:

```ini
[cells]
rules_proto = rules_proto

[external_cells]
rules_proto = git

[external_cell_rules_proto]
git_origin = https://github.com/ravi-upadhyay-pi/rules-proto.git
commit_hash = <commit>
```

Builds need Python 3. `protoc` 31.1 for Linux (x86-64, arm64) and macOS (arm64) is downloaded when the first `proto_library` is built, so there is nothing else to install.

To use a different `protoc`, declare a toolchain and name it in your root `.buckconfig`:

```starlark
# toolchains/BUCK
load("@rules_proto//proto:toolchain.bzl", "proto_toolchain")

proto_toolchain(
    name = "proto",
    protoc = "protoc",
    version = "31.1",
    visibility = ["PUBLIC"],
)
```

```ini
[proto]
toolchain = toolchains//:proto
```

## `proto_library`

```starlark
# api/BUCK
load("@rules_proto//proto:defs.bzl", "proto_library")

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

Building a `proto_library` compiles its files with `protoc`. The build fails if:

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
| `transitive_sources` | Transitive set of those dicts, for the target and all its `deps`. |

```starlark
load("@rules_proto//proto:defs.bzl", "ProtoInfo")

def _generate_impl(ctx):
    for sources in ctx.attrs.proto[ProtoInfo].transitive_sources.traverse():
        for import_path, file in sources.items():
            ...
```

## Development

```sh
buck2 build //...
buck2 test //...
tests/check_failures.sh  # Checks that invalid targets fail to build.
```
