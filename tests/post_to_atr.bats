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

# Tests for share/post-to-atr.sh, which every action uses to call the ATR API

load helpers

URL=https://releases.apache.org/api/publisher/vote/resolve

setup() {
  common_setup
  SCRIPT="$ROOT/share/post-to-atr.sh"
}

@test "posts the JSON on stdin and prints the response" {
  export STUB_BODY='{"ok":true}'
  run --separate-stderr "$SCRIPT" "$URL" "resolve the vote" <<< '{"a":1}'
  [ "$status" -eq 0 ]
  [ "$output" = '{"ok":true}' ]
  assert_json "$(cat "$STUB_LOG")" "$(jq -cn --arg url "$URL" \
    '{url:$url, method:"POST", body:"{\"a\":1}", headers:["Content-Type: application/json"]}')"
}

@test "reports a 4xx as ATR refusing, with the request ID" {
  export STUB_STATUS=400
  export STUB_BODY='{"error":"No such release","request_id":"abc123"}'
  run --separate-stderr "$SCRIPT" "$URL" "resolve the vote" <<< '{}'
  [ "$status" -eq 1 ]
  [ "$output" = "::error title=ATR refused to resolve the vote (HTTP 400)::No such release (request ID abc123)" ]
}

@test "reports a 5xx that isn't JSON as ATR being unable, with the body" {
  export STUB_STATUS=502
  export STUB_BODY='Bad Gateway'
  run --separate-stderr "$SCRIPT" "$URL" "resolve the vote" <<< '{}'
  [ "$status" -eq 1 ]
  [ "$output" = "::error title=ATR could not resolve the vote (HTTP 502)::Bad Gateway" ]
}

@test "truncates a long body to 1000 characters" {
  export STUB_STATUS=500
  STUB_BODY="$(printf 'x%.0s' {1..5000})"
  export STUB_BODY
  run --separate-stderr "$SCRIPT" "$URL" "resolve the vote" <<< '{}'
  [ "$output" = "::error title=ATR could not resolve the vote (HTTP 500)::$(printf 'x%.0s' {1..1000})" ]
}

@test "escapes ATR's error text so that it can't start another workflow command" {
  export STUB_STATUS=400
  STUB_BODY="$(jq -cn --arg e $'one\n::error::two\r::warning::three 100%' '{error:$e}')"
  export STUB_BODY
  run --separate-stderr "$SCRIPT" "$URL" "resolve the vote" <<< '{}'
  [ "$status" -eq 1 ]
  [ "${#lines[@]}" -eq 1 ]
  [ "$output" = "::error title=ATR refused to resolve the vote (HTTP 400)::one%0A::error::two%0D::warning::three 100%25" ]
}
