#!/usr/bin/env bats
# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements.  See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership.  The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License.  You may obtain a copy of the License at
#
#   http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied.  See the License for the
# specific language governing permissions and limitations
# under the License.

# Tests for .github/scripts/release-tag.sh, which the release workflow uses to check the requested version

load helpers

setup() {
  export GITHUB_REF=refs/heads/main
  SCRIPT="$ROOT/.github/scripts/release-tag.sh"
}

# Run the script with the given version, and existing tags on stdin
release() {
  local version="$1"
  shift
  run --separate-stderr "$SCRIPT" "$version" < <(printf '%s\n' "$@")
}

refused() {
  [ "$status" -eq 1 ]
  [ "$output" = "::error::$1" ]
}

@test "the first release can be any version" {
  release 0.0.1
  [ "$status" -eq 0 ]
  [ "$output" = v0.0.1 ]
}

@test "accepts a version higher than the latest release" {
  for version in 0.0.4 0.1.0 1.0.0
  do
    release "$version" v0.0.1 v0.0.3 v0.0.2
    [ "$status" -eq 0 ]
    [ "$output" = "v$version" ]
  done
}

@test "compares versions numerically, not as text" {
  release 0.0.10 v0.0.9
  [ "$status" -eq 0 ]
  [ "$output" = v0.0.10 ]
  release 0.0.9 v0.0.10
  refused "v0.0.9 must be higher than the latest release, v0.0.10"
}

@test "refuses a version that has already been released" {
  release 0.0.2 v0.0.1 v0.0.2
  refused "v0.0.2 has already been released"
}

@test "refuses a version lower than the latest release" {
  release 0.0.1 v0.0.2
  refused "v0.0.1 must be higher than the latest release, v0.0.2"
}

@test "ignores tags that aren't in the release format" {
  release 0.0.1 v9.9.9-test 99 latest release-1.0.0
  [ "$status" -eq 0 ]
  [ "$output" = v0.0.1 ]
}

@test "refuses versions that don't look like 1.2.3" {
  for version in "" v0.0.1 0.0 0.0.1.2 0.0.1-rc1 01.0.0 "0.0.1 " "1.0.0; rm -rf /"
  do
    release "$version"
    refused "Version must look like 1.2.3, without a leading v"
  done
}

@test "refuses to release from anywhere but main" {
  for ref in refs/heads/feature refs/tags/v0.0.1 refs/pull/1/merge ""
  do
    export GITHUB_REF="$ref"
    release 0.0.1
    [ "$status" -eq 1 ]
    [[ "$output" == "::error::Releases can only be made from main, not "* ]]
  done
}
