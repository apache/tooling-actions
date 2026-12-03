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

# Tests for the release-on-atr action's scripts

load helpers

ATR=https://releases.apache.org

setup() {
  common_setup
  export INPUTS_VERSION=1.2.3
  export INPUTS_RESOLVE=true
  export INPUTS_RESOLVE_RESOLUTION=passed
  export INPUTS_ANNOUNCE=false
  export INPUTS_ANNOUNCE_EMAIL_TO=""
  export INPUTS_ANNOUNCE_BODY=""
}

announcing() {
  export INPUTS_ANNOUNCE=true
  export INPUTS_ANNOUNCE_EMAIL_TO=announce@apache.org
  export INPUTS_ANNOUNCE_BODY="Released!"
}

# Check that check-inputs.sh refuses the current inputs with the given message
refused() {
  run --separate-stderr "$ROOT/release-on-atr/check-inputs.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "::error::$1" ]
}

accepted() {
  run --separate-stderr "$ROOT/release-on-atr/check-inputs.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "" ]
}

@test "check-inputs: accepts resolving" {
  accepted
}

@test "check-inputs: accepts resolving then announcing" {
  announcing
  accepted
}

@test "check-inputs: accepts announcing without resolving, ignoring the resolution" {
  announcing
  export INPUTS_RESOLVE=false
  export INPUTS_RESOLVE_RESOLUTION=""
  accepted
}

@test "check-inputs: refuses hosts outside apache.org" {
  for host in releases.example.com releases.apache.org.example.com example.com/.apache.org
  do
    export INPUTS_ATR_HOST="$host"
    refused "atr-host must be a host name ending in .apache.org"
  done
}

@test "check-inputs: refuses an empty version" {
  export INPUTS_VERSION=""
  refused "version is required"
}

@test "check-inputs: refuses resolve and announce that aren't true or false" {
  export INPUTS_RESOLVE=yes
  refused "resolve must be true or false"
  export INPUTS_RESOLVE=true
  export INPUTS_ANNOUNCE=TRUE
  refused "announce must be true or false"
}

@test "check-inputs: refuses doing nothing" {
  export INPUTS_RESOLVE=false
  refused "Nothing to do - set resolve or announce to true"
}

@test "check-inputs: refuses an unknown resolution" {
  for resolution in "" approved PASSED
  do
    export INPUTS_RESOLVE_RESOLUTION="$resolution"
    refused "resolve-resolution must be passed, failed or cancelled"
  done
}

@test "check-inputs: refuses announcing a vote that didn't pass" {
  announcing
  export INPUTS_RESOLVE_RESOLUTION=failed
  refused "Can only announce a release whose vote passed"
}

@test "check-inputs: refuses announcing without a recipient or body" {
  announcing
  export INPUTS_ANNOUNCE_EMAIL_TO=""
  refused "announce-email-to is required when announce is true"
  export INPUTS_ANNOUNCE_EMAIL_TO=announce@apache.org
  export INPUTS_ANNOUNCE_BODY=""
  refused "announce-body is required when announce is true"
}

@test "resolve-vote: posts the resolution to ATR" {
  run "$ROOT/release-on-atr/resolve-vote.sh"
  [ "$status" -eq 0 ]
  assert_json "$(posts)" "{\"url\":\"$ATR/api/publisher/vote/resolve\",
    \"body\":{\"publisher\":\"github\",\"jwt\":\"$FAKE_JWT\",\"version\":\"1.2.3\",\"resolution\":\"passed\"}}"
}

@test "resolve-vote: uses the given ATR host" {
  export INPUTS_ATR_HOST=releases-stage.apache.org
  run "$ROOT/release-on-atr/resolve-vote.sh"
  [ "$(jq -r .url "$STUB_LOG")" = "https://releases-stage.apache.org/api/publisher/vote/resolve" ]
}

@test "resolve-vote: fails when ATR refuses" {
  export STUB_STATUS=409
  export STUB_BODY='{"error":"Vote already resolved","request_id":"r1"}'
  run --separate-stderr "$ROOT/release-on-atr/resolve-vote.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "::error title=ATR refused to resolve the vote (HTTP 409)::Vote already resolved (request ID r1)" ]
}

@test "announce-release: posts the announcement to ATR" {
  announcing
  run "$ROOT/release-on-atr/announce-release.sh"
  [ "$status" -eq 0 ]
  assert_json "$(posts)" "{\"url\":\"$ATR/api/publisher/release/announce\",
    \"body\":{\"publisher\":\"github\",\"jwt\":\"$FAKE_JWT\",\"version\":\"1.2.3\",
      \"email_to\":\"announce@apache.org\",\"body\":\"Released!\",\"path_suffix\":\"\"}}"
}
