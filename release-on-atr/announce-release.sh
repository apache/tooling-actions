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

# Announce a release whose vote has passed
# Environment: INPUTS_ATR_HOST, INPUTS_VERSION, INPUTS_ANNOUNCE_EMAIL_TO, INPUTS_ANNOUNCE_BODY, JWT
set -euo pipefail

share="$(dirname "${BASH_SOURCE[0]}")/../share"
# ATR announces the latest revision when none is given, which is the one voted on
# ATR requires a path suffix but doesn't use it, and treats an empty one as not given
jq -n --arg publisher github \
      --arg jwt "$JWT" \
      --arg version "$INPUTS_VERSION" \
      --arg email_to "$INPUTS_ANNOUNCE_EMAIL_TO" \
      --arg body "$INPUTS_ANNOUNCE_BODY" \
      '{publisher:$publisher, jwt:$jwt, version:$version, email_to:$email_to, body:$body, path_suffix:""}' |
  "$share/post-to-atr.sh" "https://${INPUTS_ATR_HOST}/api/publisher/release/announce" "announce the release"
