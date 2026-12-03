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

# Register the ephemeral SSH public key with ATR, so that it can be used to upload
# Environment: INPUTS_ATR_HOST, INPUTS_PROJECT, JWT, SSH_PUBLIC_KEY, SOURCE_COMMIT
set -euo pipefail

share="$(dirname "${BASH_SOURCE[0]}")/../share"
: "${INPUTS_PROJECT:?project is required}"
# ATR treats an empty source commit as not declared
jq -n --arg publisher github \
      --arg jwt "$JWT" \
      --arg project "$INPUTS_PROJECT" \
      --arg key "$SSH_PUBLIC_KEY" \
      --arg commit "$SOURCE_COMMIT" \
      '{publisher:$publisher, jwt:$jwt, project:$project, ssh_key:$key, source_commit:$commit}' |
  "$share/post-to-atr.sh" "https://${INPUTS_ATR_HOST}/api/publisher/ssh/register" "register the SSH key"
