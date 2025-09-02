#!/usr/bin/env bash

script_dir=$(realpath $(dirname "$0"))

cd "$script_dir/../.tools/toolfetcher"

go run . -to $1 -versionfile "$script_dir/../.tools/TOOL_VERSIONS" $2
