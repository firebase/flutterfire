#!/usr/bin/env zsh

# Copyright 2026 Google LLC
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#      http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

setopt errexit nounset pipefail extendedglob

say() {
  builtin print -r -- "$@"
}

run_command() {
  say "Running command:" "$@"
  "$@"
}

print_podman_compose_service_status() {
  if [[ $# -ne 1 ]] ; then
    echo "ERROR: print_podman_compose_service_status expects exactly 1 argument, but got $#: $@" >&2
    exit 1
  fi
  podman compose ps --format=json | jq -re '.[] | select(.Labels["com.docker.compose.service"] == "'"$1"'") | .Status'
}

wait_for_healthy_podman_compose_service() {
  if [[ $# -ne 1 ]] ; then
    echo "ERROR: wait_for_healthy_podman_compose_service expects exactly 1 argument, but got $#: $@" >&2
    exit 1
  fi
  typeset -r service="$1"

  say "Waiting for Podman service '${service}' to to be healthy..."
  typeset health_check_number=0
  while : ; do
    (( health_check_number++ )) || true
    typeset service_status="$(print_podman_compose_service_status "${service}")"
    say "Podman service '${service}' health check ${health_check_number}: ${service_status}"

    if [[ ${service_status} == *"(healthy)"* ]] ; then
      say "Podman service '${service}' appears to be healthy after ${health_check_number} seconds"
      break
    elif (( ${health_check_number} == 30 )) ; then
      say "ERROR: Podman service '${service}' does *not* appear to be healthy after ${health_check_number} seconds" >&2
      exit 1
    fi

    sleep 1s
  done
}

cd "${0:A:h}"
run_command chmod a+r postgres_init.sql servers.json
run_command podman compose up -d
wait_for_healthy_podman_compose_service postgres
