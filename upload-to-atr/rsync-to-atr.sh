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

# Upload the contents of a local directory to ATR using rsync over SSH
# Environment: INPUTS_SRC, INPUTS_SSH_PORT, INPUTS_ATR_HOST, INPUTS_PROJECT, INPUTS_VERSION, SSH_PRIVATE_KEY_PATH
set -euxo pipefail

if ! [[ "${INPUTS_SSH_PORT}" =~ ^[0-9]+$ ]]
then
  echo "::error::ssh-port must be an integer"
  exit 1
fi
: "${INPUTS_PROJECT:?project is required}"
: "${INPUTS_VERSION:?version is required}"
if [[ -z "${INPUTS_SRC}" ]]
then
  echo "::error::src cannot be empty"
  exit 1
fi
command -v rsync > /dev/null || { sudo apt-get update -y && sudo apt-get install -y rsync; }
src="${INPUTS_SRC}"
case "$src" in */) ;; *) src="$src/";; esac
rsync -av \
  -e "ssh -p ${INPUTS_SSH_PORT} -i $SSH_PRIVATE_KEY_PATH -o StrictHostKeyChecking=accept-new" \
  -- \
  "$src" "github@${INPUTS_ATR_HOST}:/${INPUTS_PROJECT}/${INPUTS_VERSION}/"
