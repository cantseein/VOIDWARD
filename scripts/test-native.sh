#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .build
swiftc -O -whole-module-optimization -module-cache-path .build/modules Sources/VOIDWARD/{Game,Station,Catalog,Combat,Simulation,Snapshot,BattlefieldCamera,ResolutionBudget,Archive}.swift tests/VOIDWARDTests/GameTests.swift -o .build/GameTests
.build/GameTests
