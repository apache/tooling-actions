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

# Record a distribution of a release on ATR
# Environment: INPUTS_ATR_HOST, INPUTS_VERSION, INPUTS_PLATFORM, INPUTS_DISTRIBUTION_OWNER_NAMESPACE,
# INPUTS_DISTRIBUTION_PACKAGE, INPUTS_DISTRIBUTION_VERSION, INPUTS_STAGING, INPUTS_DETAILS, JWT
set -euo pipefail

share="$(dirname "${BASH_SOURCE[0]}")/../share"
STAGING_JSON=false
[ "${INPUTS_STAGING}" = "true" ] && STAGING_JSON=true
DETAILS_JSON=false
[ "${INPUTS_DETAILS}" = "true" ] && DETAILS_JSON=true
jq -n --arg publisher github \
      --arg jwt "$JWT" \
      --arg version "$INPUTS_VERSION" \
      --arg platform "$INPUTS_PLATFORM" \
      --arg distribution_owner_namespace "$INPUTS_DISTRIBUTION_OWNER_NAMESPACE" \
      --arg distribution_package "$INPUTS_DISTRIBUTION_PACKAGE" \
      --arg distribution_version "$INPUTS_DISTRIBUTION_VERSION" \
      --argjson staging "$STAGING_JSON" \
      --argjson details "$DETAILS_JSON" \
      '{publisher:$publisher, jwt:$jwt, version:$version, platform:$platform, distribution_owner_namespace:$distribution_owner_namespace, distribution_package:$distribution_package, distribution_version:$distribution_version, staging:$staging, details:$details}' |
  "$share/post-to-atr.sh" "https://${INPUTS_ATR_HOST}/api/publisher/distribution/record" "record the distribution"
