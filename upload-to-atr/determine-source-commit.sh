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

# Work out which commit to declare as the source of the upload, setting it as the source_commit step output
# Environment: INPUTS_SOURCE_COMMIT
set -euo pipefail

commit="${INPUTS_SOURCE_COMMIT,,}"
if [[ -z "$commit" ]]
then
  # Only use the workspace checkout if it's of this repository, otherwise we'd declare an unrelated commit
  if origin="$(git -C "$GITHUB_WORKSPACE" remote get-url origin 2> /dev/null)"
  then
    origin="${origin%.git}"
    if [[ "${origin,,}" == "${GITHUB_SERVER_URL,,}/${GITHUB_REPOSITORY,,}" ]]
    then
      commit="$(git -C "$GITHUB_WORKSPACE" rev-parse HEAD)"
    fi
  fi
fi
if [[ -n "$commit" ]]
then
  if ! [[ "$commit" =~ ^[0-9a-f]{40}$ ]]
  then
    echo "::error::source-commit must be a 40 character commit hash"
    exit 1
  fi
  if [[ "$commit" != "$GITHUB_SHA" ]]
  then
    echo "::notice::Declaring source commit $commit, which differs from the triggering commit $GITHUB_SHA"
  fi
fi
echo "source_commit=$commit" >> "$GITHUB_OUTPUT"
