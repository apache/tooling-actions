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

# Check every input before minting a token, so that a bad input can't leave a half finished release
# Environment: INPUTS_ATR_HOST, INPUTS_VERSION, INPUTS_RESOLVE, INPUTS_RESOLVE_RESOLUTION, INPUTS_ANNOUNCE,
# INPUTS_ANNOUNCE_EMAIL_TO, INPUTS_ANNOUNCE_BODY
set -euo pipefail

if ! [[ "${INPUTS_ATR_HOST}" =~ ^[A-Za-z0-9.-]+\.apache\.org$ ]]
then
  echo "::error::atr-host must be a host name ending in .apache.org"
  exit 1
fi
if [[ -z "${INPUTS_VERSION}" ]]; then echo "::error::version is required"; exit 1; fi
for flag in "resolve=${INPUTS_RESOLVE}" "announce=${INPUTS_ANNOUNCE}"
do
  case "${flag#*=}" in
    true|false) ;;
    *) echo "::error::${flag%%=*} must be true or false"; exit 1;;
  esac
done
if [[ "${INPUTS_RESOLVE}" == false && "${INPUTS_ANNOUNCE}" == false ]]
then
  echo "::error::Nothing to do - set resolve or announce to true"
  exit 1
fi
if [[ "${INPUTS_RESOLVE}" == true ]]
then
  case "${INPUTS_RESOLVE_RESOLUTION}" in
    passed|failed|cancelled) ;;
    *) echo "::error::resolve-resolution must be passed, failed or cancelled"; exit 1;;
  esac
  if [[ "${INPUTS_ANNOUNCE}" == true && "${INPUTS_RESOLVE_RESOLUTION}" != passed ]]
  then
    echo "::error::Can only announce a release whose vote passed"
    exit 1
  fi
fi
if [[ "${INPUTS_ANNOUNCE}" == true ]]
then
  if [[ -z "${INPUTS_ANNOUNCE_EMAIL_TO}" ]]; then echo "::error::announce-email-to is required when announce is true"; exit 1; fi
  if [[ -z "${INPUTS_ANNOUNCE_BODY}" ]]; then echo "::error::announce-body is required when announce is true"; exit 1; fi
fi
