#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -parse-as-library Sources/Post/*.swift Tests/Regression.swift -o .build/regression
.build/regression
