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

source "${0:A:h}/util/say.zsh"

typeset -r project_root_dir="${0:A:h:h}"

if (( # != 0 )); then
  {
    say_error "Expected zero command-line arguments, but got $#: $*"
    say "Usage: ${0:t}"
    say "This command will run zshellcheck on all known zsh files"
  } >&2
  exit 2
fi

typeset -r zsh_files=(
  ${project_root_dir}/scripts/**/*.zsh(N)
)

typeset -r args=(
  "zshellcheck"
  "-severity"
  "style"
  "${zsh_files[@]}"
)

say_args "${args[@]}"
exec "${args[@]}" # zshellcheck disable=ZC1909
