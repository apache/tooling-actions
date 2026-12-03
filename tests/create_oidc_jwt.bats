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

# Tests for share/create-oidc-jwt.sh, which every action uses to get a token for ATR

load helpers

setup() {
  common_setup
  SCRIPT="$ROOT/share/create-oidc-jwt.sh"
}

@test "requests a token with ATR as the audience, then masks and outputs it" {
  run --separate-stderr "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$output" = "::add-mask::$FAKE_JWT" ]
  [ "$(step_output jwt)" = "$FAKE_JWT" ]
  assert_json "$(cat "$STUB_LOG")" "$(jq -cn --arg url "$TOKEN_URL&audience=https://releases.apache.org/" \
    '{url:$url, method:"GET", body:"", headers:["Authorization: bearer request-token"]}')"
}

@test "uses the given ATR host as the audience" {
  export INPUTS_ATR_HOST=releases-stage.apache.org
  run "$SCRIPT"
  [ "$status" -eq 0 ]
  [ "$(jq -r .url "$STUB_LOG")" = "$TOKEN_URL&audience=https://releases-stage.apache.org/" ]
}

@test "refuses hosts outside apache.org before requesting a token" {
  for host in releases.example.com releases.apache.org.example.com example.com/.apache.org apache.org ""
  do
    export INPUTS_ATR_HOST="$host"
    run --separate-stderr "$SCRIPT"
    [ "$status" -eq 1 ]
    [ "$output" = "::error::atr-host must be a host name ending in .apache.org" ]
  done
  assert_no_requests
}

@test "explains that the job needs the id-token permission" {
  unset ACTIONS_ID_TOKEN_REQUEST_URL ACTIONS_ID_TOKEN_REQUEST_TOKEN
  run --separate-stderr "$SCRIPT"
  [ "$status" -eq 1 ]
  [ "$output" = "::error::Unable to request a GitHub OIDC token - the job needs the 'id-token: write' permission" ]
  assert_no_requests
}

@test "fails when GitHub returns no token" {
  export STUB_TOKEN_BODY='{}'
  run --separate-stderr "$SCRIPT"
  [ "$status" -eq 1 ]
  [ "$output" = "::error::GitHub did not return an OIDC token" ]
  [ ! -s "$GITHUB_OUTPUT" ]
}
