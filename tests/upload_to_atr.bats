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

# Tests for the upload-to-atr action's scripts

load helpers

COMMIT=0123456789abcdef0123456789abcdef01234567

setup() {
  common_setup
  export INPUTS_PROJECT=example
  export INPUTS_VERSION=1.2.3
  export INPUTS_SRC=dist
  export INPUTS_SSH_PORT=2222
  export INPUTS_SOURCE_COMMIT=""
  export SSH_PUBLIC_KEY="ssh-ed25519 AAAA test"
  export SSH_PRIVATE_KEY_PATH="$RUNNER_TEMP/ssh_key"
  export SOURCE_COMMIT=""
}

# Make the workspace a one commit checkout with the given origin
checkout() {
  git -C "$GITHUB_WORKSPACE" init --quiet
  git -C "$GITHUB_WORKSPACE" remote add origin "$1"
  git -C "$GITHUB_WORKSPACE" -c user.name=Test -c user.email=test@example.com commit --quiet --allow-empty -m Test
}

@test "generate-ssh-key: outputs a new key's private key path and public key" {
  run "$ROOT/upload-to-atr/generate-ssh-key.sh"
  [ "$status" -eq 0 ]
  [ "$(step_output ssh_private_key_path)" = "$RUNNER_TEMP/ssh_key" ]
  [ -f "$RUNNER_TEMP/ssh_key" ]
  [ "$(step_output ssh_public_key)" = "$(cat "$RUNNER_TEMP/ssh_key.pub")" ]
  [[ "$(step_output ssh_public_key)" == "ssh-ed25519 "* ]]
}

@test "determine-source-commit: declares nothing without an input or a checkout" {
  run --separate-stderr "$ROOT/upload-to-atr/determine-source-commit.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "" ]
  [ "$(cat "$GITHUB_OUTPUT")" = "source_commit=" ]
}

@test "determine-source-commit: lowercases the input and notes that it differs from the trigger" {
  export INPUTS_SOURCE_COMMIT="${COMMIT^^}"
  run --separate-stderr "$ROOT/upload-to-atr/determine-source-commit.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "::notice::Declaring source commit $COMMIT, which differs from the triggering commit $TRIGGER_SHA" ]
  [ "$(step_output source_commit)" = "$COMMIT" ]
}

@test "determine-source-commit: doesn't note an input that matches the trigger" {
  export INPUTS_SOURCE_COMMIT="$TRIGGER_SHA"
  run --separate-stderr "$ROOT/upload-to-atr/determine-source-commit.sh"
  [ "$status" -eq 0 ]
  [ "$output" = "" ]
  [ "$(step_output source_commit)" = "$TRIGGER_SHA" ]
}

@test "determine-source-commit: refuses an input that isn't a full commit hash" {
  for commit in abc123 "${COMMIT}0" gggggggggggggggggggggggggggggggggggggggg
  do
    export INPUTS_SOURCE_COMMIT="$commit"
    run --separate-stderr "$ROOT/upload-to-atr/determine-source-commit.sh"
    [ "$status" -eq 1 ]
    [ "$output" = "::error::source-commit must be a 40 character commit hash" ]
  done
  [ ! -s "$GITHUB_OUTPUT" ]
}

@test "determine-source-commit: declares the checkout when it's of this repository" {
  for origin in https://github.com/apache/example https://github.com/apache/example.git https://GitHub.com/APACHE/EXAMPLE.git
  do
    rm -rf "$GITHUB_WORKSPACE" && mkdir "$GITHUB_WORKSPACE"
    : > "$GITHUB_OUTPUT"
    checkout "$origin"
    run "$ROOT/upload-to-atr/determine-source-commit.sh"
    [ "$status" -eq 0 ]
    [ "$(step_output source_commit)" = "$(git -C "$GITHUB_WORKSPACE" rev-parse HEAD)" ]
  done
}

@test "determine-source-commit: ignores a checkout of another repository" {
  checkout https://github.com/apache/something-else.git
  run "$ROOT/upload-to-atr/determine-source-commit.sh"
  [ "$status" -eq 0 ]
  [ "$(cat "$GITHUB_OUTPUT")" = "source_commit=" ]
}

@test "register-ssh-key: posts the key, project and source commit to ATR" {
  export SOURCE_COMMIT="$COMMIT"
  run "$ROOT/upload-to-atr/register-ssh-key.sh"
  [ "$status" -eq 0 ]
  assert_json "$(posts)" "{\"url\":\"https://releases.apache.org/api/publisher/ssh/register\",
    \"body\":{\"publisher\":\"github\",\"jwt\":\"$FAKE_JWT\",\"project\":\"example\",
      \"ssh_key\":\"ssh-ed25519 AAAA test\",\"source_commit\":\"$COMMIT\"}}"
}

@test "register-ssh-key: refuses an empty project without contacting ATR" {
  export INPUTS_PROJECT=""
  run "$ROOT/upload-to-atr/register-ssh-key.sh"
  [ "$status" -ne 0 ]
  assert_no_requests
}

@test "register-ssh-key: fails when ATR refuses" {
  export STUB_STATUS=403
  export STUB_BODY='{"error":"Not a trusted publisher"}'
  run --separate-stderr "$ROOT/upload-to-atr/register-ssh-key.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "::error title=ATR refused to register the SSH key (HTTP 403)::Not a trusted publisher" ]
}

@test "rsync-to-atr: uploads the directory's contents with the ephemeral key" {
  run "$ROOT/upload-to-atr/rsync-to-atr.sh"
  [ "$status" -eq 0 ]
  assert_json "$(cat "$RSYNC_LOG")" "$(jq -cn --arg key "$SSH_PRIVATE_KEY_PATH" \
    '["-av", "-e", "ssh -p 2222 -i \($key) -o StrictHostKeyChecking=accept-new", "--",
      "dist/", "github@releases.apache.org:/example/1.2.3/"]')"
}

@test "rsync-to-atr: adds a trailing slash to src only when it's missing" {
  for src in out out/ a/b
  do
    : > "$RSYNC_LOG"
    export INPUTS_SRC="$src"
    run "$ROOT/upload-to-atr/rsync-to-atr.sh"
    [ "$(jq -r '.[-2]' "$RSYNC_LOG")" = "${src%/}/" ]
  done
}

@test "rsync-to-atr: uses the given host and port" {
  export INPUTS_ATR_HOST=releases-stage.apache.org
  export INPUTS_SSH_PORT=2200
  run "$ROOT/upload-to-atr/rsync-to-atr.sh"
  [ "$status" -eq 0 ]
  [[ "$(jq -r '.[2]' "$RSYNC_LOG")" == "ssh -p 2200 "* ]]
  [ "$(jq -r '.[-1]' "$RSYNC_LOG")" = "github@releases-stage.apache.org:/example/1.2.3/" ]
}

@test "rsync-to-atr: refuses a port that isn't a number" {
  export INPUTS_SSH_PORT="22 -o ProxyCommand=evil"
  run --separate-stderr "$ROOT/upload-to-atr/rsync-to-atr.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "::error::ssh-port must be an integer" ]
  [ ! -s "$RSYNC_LOG" ]
}

@test "rsync-to-atr: refuses an empty src" {
  export INPUTS_SRC=""
  run --separate-stderr "$ROOT/upload-to-atr/rsync-to-atr.sh"
  [ "$status" -eq 1 ]
  [ "$output" = "::error::src cannot be empty" ]
  [ ! -s "$RSYNC_LOG" ]
}
