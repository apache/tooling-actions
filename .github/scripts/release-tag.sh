#!/usr/bin/env bash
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

# Check a requested release version and print its tag
# Usage: release-tag.sh VERSION < EXISTING_TAGS
# The version must look like 1.2.3, be released from main, and be higher than every existing release tag
# Environment: GITHUB_REF
set -euo pipefail

version="${1:-}"
if ! [[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]]
then
  echo "::error::Version must look like 1.2.3, without a leading v"
  exit 1
fi
if [[ "${GITHUB_REF:-}" != refs/heads/main ]]
then
  echo "::error::Releases can only be made from main, not ${GITHUB_REF:-an unknown ref}"
  exit 1
fi
tag="v$version"

# Only compare against tags in our release format, so that any other tag can't block a release
latest="$(grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | sort -V | tail -n 1 || true)"
if [[ -n "$latest" ]]
then
  if [[ "$tag" == "$latest" ]]
  then
    echo "::error::$tag has already been released"
    exit 1
  fi
  if [[ "$(printf '%s\n' "$latest" "$tag" | sort -V | tail -n 1)" != "$tag" ]]
  then
    echo "::error::$tag must be higher than the latest release, $latest"
    exit 1
  fi
fi
echo "$tag"
