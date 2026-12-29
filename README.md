# rules-proto

Buck2 rules for sharing `.proto` files between targets, whichever language or code generator uses them.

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
| `deps` | `proto_library` targets that `srcs` import. |

A list imports each file as `<package>/<file>`, or `<file>` in the root package. Use a dict to choose the exact import path, for example for files from a downloaded archive:

```starlark
proto_library(
    name = "semver_proto",
    srcs = {
        "build/bazel/semver/semver.proto": ":remote_apis[build/bazel/semver/semver.proto]",
    },
)
```

The build fails if two different files, in a target or its transitive `deps`, share an import path.

## `ProtoInfo`

Rules that read `.proto` files, such as code generators, get them from the `ProtoInfo` provider:

| Field | Meaning |
|---|---|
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
```
