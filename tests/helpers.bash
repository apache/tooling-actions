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

# Shared setup for the bats tests
# Each test gets the stubs first on PATH, its own GitHub-like environment, and a token request that succeeds

bats_require_minimum_version 1.5.0

# shellcheck disable=SC2034 # Used by the test files that load this
ROOT="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
FAKE_JWT=fake-jwt
TOKEN_URL='https://token.invalid/request?api-version=2.0'
TRIGGER_SHA=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa

common_setup() {
  PATH="$BATS_TEST_DIRNAME/stubs:$PATH"
  export STUB_LOG="$BATS_TEST_TMPDIR/curl.jsonl"
  export RSYNC_LOG="$BATS_TEST_TMPDIR/rsync.jsonl"
  : > "$STUB_LOG"
  : > "$RSYNC_LOG"
  export STUB_STATUS=200
  export STUB_BODY='{}'
  export STUB_TOKEN_BODY="{\"value\":\"$FAKE_JWT\"}"

  export GITHUB_OUTPUT="$BATS_TEST_TMPDIR/github_output"
  : > "$GITHUB_OUTPUT"
  export RUNNER_TEMP="$BATS_TEST_TMPDIR/runner_temp"
  export GITHUB_WORKSPACE="$BATS_TEST_TMPDIR/workspace"
  mkdir -p "$RUNNER_TEMP" "$GITHUB_WORKSPACE"
  export GITHUB_SHA="$TRIGGER_SHA"
  export GITHUB_SERVER_URL=https://github.com
  export GITHUB_REPOSITORY=apache/example
  export ACTIONS_ID_TOKEN_REQUEST_URL="$TOKEN_URL"
  export ACTIONS_ID_TOKEN_REQUEST_TOKEN=request-token
  export INPUTS_ATR_HOST=releases.apache.org
  export JWT="$FAKE_JWT"
}

# Print the URL and JSON body of each POST, one compact JSON object per line
posts() {
  jq -c 'select(.method == "POST") | {url, body: (.body | fromjson)}' "$STUB_LOG"
}

# Print the value of a step output
step_output() {
  sed -n "s/^$1=//p" "$GITHUB_OUTPUT"
}

# Compare two JSON documents, ignoring key order and showing both when they differ
assert_json() {
  local actual="$1" expected="$2"
  if [[ "$(jq -cS . <<< "$actual")" != "$(jq -cS . <<< "$expected")" ]]
  then
    echo "expected: $(jq -cS . <<< "$expected")" >&2
    echo "actual:   $(jq -cS . <<< "$actual")" >&2
    return 1
  fi
}

# Check that nothing was sent to GitHub or ATR
assert_no_requests() {
  if [[ -s "$STUB_LOG" ]]
  then
    echo "expected no requests, but got:" >&2
    cat "$STUB_LOG" >&2
    return 1
  fi
}
