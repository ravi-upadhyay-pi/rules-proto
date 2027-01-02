# rules-proto

Weldlang rules for checking `.proto` files and sharing them between targets, whichever language or code generator uses them.

## Setup

Add this repository and [`rules-blood`](https://github.com/ravi-upadhyay-pi/rules-blood), which builds its helper program, as dependencies in your root `BUILD`:

```text
git_dep(
    name: "rules_blood",
    url: "https://github.com/ravi-upadhyay-pi/rules-blood.git",
    branch: "native-weld",
)

git_dep(
    name: "rules_proto",
    url: "https://github.com/ravi-upadhyay-pi/rules-proto.git",
    branch: "native-weld",
)
```

Building the first `proto_library` downloads `protoc` 31.1 and Blood for Linux (x86-64, arm64) or macOS (arm64). Clang 16 or newer is the only tool you need to install.

To use a different `protoc`, declare a toolchain and set `proto.toolchain` in your root `BUILD`:

```text
# toolchains/BUILD
load("@rules_proto//rules:toolchain.weld", tc)

tc.proto_toolchain(
    name: "proto",
    protoc: "//tools:protoc",
    version: "31.1",
    visibility: ["PUBLIC"],
)
```

```text
# Root BUILD
repo(
    name: "root",
    config: {
        proto: {
            toolchain: "@root//toolchains:proto",
        },
    },
)
```

Use a repository-qualified label so it resolves identically across repositories.

## `proto_library`

```text
# api/BUILD
load("@rules_proto//rules:defs.weld", proto)

proto.proto_library(
    name: "user_proto",
    srcs: ["user.proto"],  // import "api/user.proto";
)

proto.proto_library(
    name: "account_proto",
    srcs: ["account.proto"],
    deps: [":user_proto"],
)
```

| Attribute | Meaning |
|---|---|
| `srcs` | List of `.proto` files, imported as `<package>/<file>` (or `<file>` at root). |
| `named_srcs` | Map from exact import path to `.proto` file (for example from `http_archive` subtargets). |
| `deps` | `proto_library` targets that `srcs` and `named_srcs` import directly. |

```text
proto.proto_library(
    name: "semver_proto",
    named_srcs: {
        "build/bazel/semver/semver.proto": ":remote_apis[semver]",
    },
)
```

Building a `proto_library` compiles its files with `protoc` into `<name>.desc`. The build fails if:

- a file has a syntax or type error;
- a file imports something that no direct dependency provides, including well-known types such as `google/protobuf/timestamp.proto`;
- none of a dependency's files are imported;
- two different files, in the target or its transitive `deps`, have the same import path.

A `proto_library` without `srcs` or `named_srcs` groups other targets for a code generator.

## `ProtoInfo`

| Field | Meaning |
|---|---|
| `descriptor_set` | Compiled `FileDescriptorSet` for the target's own sources, with comments and all options. Empty if there are none. |
| `direct_sources` | `ProtoSourceSet` (`package`, `srcs`, `named_srcs`, `named_dir`) for the target's own sources. |
| `transitive_descriptor_sets` | Deduplicated list of descriptor sets for the target and all its `deps`. |
| `transitive_sources` | Deduplicated list of `ProtoSourceSet`s for the target and all its `deps`. |
| `transitive_inputs` | Deduplicated list of staged source files and `named_dir` trees needed by code generators. |

## Development

```sh
weld build //...
weld test //...
```
