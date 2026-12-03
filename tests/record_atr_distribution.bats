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

# Tests for the record-atr-distribution action's scripts

load helpers

setup() {
  common_setup
  export INPUTS_VERSION=1.2.3
  export INPUTS_PLATFORM=maven
  export INPUTS_DISTRIBUTION_OWNER_NAMESPACE=org.apache.example
  export INPUTS_DISTRIBUTION_PACKAGE=example-core
  export INPUTS_DISTRIBUTION_VERSION=1.2.3
  export INPUTS_STAGING=false
  export INPUTS_DETAILS=false
}

@test "record-distribution: posts the distribution to ATR" {
  run "$ROOT/record-atr-distribution/record-distribution.sh"
  [ "$status" -eq 0 ]
  assert_json "$(posts)" "{\"url\":\"https://releases.apache.org/api/publisher/distribution/record\",
    \"body\":{\"publisher\":\"github\",\"jwt\":\"$FAKE_JWT\",\"version\":\"1.2.3\",\"platform\":\"maven\",
      \"distribution_owner_namespace\":\"org.apache.example\",\"distribution_package\":\"example-core\",
      \"distribution_version\":\"1.2.3\",\"staging\":false,\"details\":false}}"
}

@test "record-distribution: sends staging and details as JSON booleans" {
  export INPUTS_STAGING=true
  export INPUTS_DETAILS=true
  run "$ROOT/record-atr-distribution/record-distribution.sh"
  [ "$status" -eq 0 ]
  [ "$(posts | jq -c '.body | [.staging, .details]')" = "[true,true]" ]
}

@test "record-distribution: fails when ATR refuses" {
  export STUB_STATUS=400
  export STUB_BODY='{"error":"Unknown platform","request_id":"r2"}'
  run --separate-stderr "$ROOT/record-atr-distribution/record-distribution.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "::error title=ATR refused to record the distribution (HTTP 400)::Unknown platform (request ID r2)" ]
}
