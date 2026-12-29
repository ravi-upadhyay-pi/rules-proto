#!/bin/sh
# Checks that `buck2 build` rejects each invalid `proto_library` in `tests/fixtures`, using a temporary workspace.
set -eu
expect_failure() {
  if output=$(buck2 build "//fixtures:$1" 2>&1); then
    echo "FAIL $1: the build succeeded"
    exit 1
  fi
  case $output in
    *"$2"*) echo "ok $1" ;;
    *) echo "FAIL $1: the output does not contain: $2"; echo "$output"; exit 1 ;;
  esac
}
repository=$(cd "$(dirname "$0")/.." && pwd)
workspace=$(mktemp -d)
trap 'cd "$workspace" && buck2 kill; rm -rf "$workspace"' EXIT
cp -R "$repository/.buckconfig" "$repository/proto" "$workspace"
cp -R "$repository/tests/fixtures" "$workspace/fixtures"
mv "$workspace/fixtures/BUCK.fixture" "$workspace/fixtures/BUCK"
cd "$workspace"
buck2 build //fixtures:valid
expect_failure syntax_error "syntax_error.proto:6:17: Expected field number."
expect_failure missing_dep 'Import "fixtures/base.proto" was not found'
expect_failure missing_well_known_dep 'Import "google/protobuf/timestamp.proto" was not found'
expect_failure transitive_only_dep "missing direct dep for import 'fixtures/base.proto'"
expect_failure unused_dep "unused dep rules_proto//fixtures:middle: none of ['fixtures/middle.proto'] are imported"
expect_failure conflict_between_deps "conflicting import path 'fixtures/base.proto'"
expect_failure conflict_with_transitive_dep "conflicting import path 'fixtures/base.proto'"
expect_failure repeated_src "two files in \`srcs\` have the same import path"
