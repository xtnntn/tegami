#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -parse-as-library Sources/Post/*.swift Tests/Regression.swift Tests/Regions.swift Tests/Memory.swift -o .build/regression
.build/regression
swiftc -parse-as-library Sources/Mac/Updates.swift Tests/UpdateTests.swift -o .build/update-tests
.build/update-tests
