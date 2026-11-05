#!/bin/bash
# evac_plan.sh — the two host batches of findings/23, one after the other (at most four guests of this study at a time):
#   A: 3 h aged production mix — production form + evacuation, production form without (same steer14 binary), soft watermark +
#      evacuation, and the steer10 production form as the batch control;
#   P: the 25 min memory-full pilot for the same four.
# Each batch waits for room on the host (host/evac_batch.sh), then launches its four guests within a minute of each other.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); cd "$(dirname "$HERE")"
REP=${REP:-1}; CREP=${CREP:-23}   # control = run23 of the existing steer10 arms (numeric, so the older tables' globs see it)
"$HERE/evac_batch.sh" A \
  steer14agecaprsv32wmstrictevac:$REP:2371:16200:steer14 \
  steer14agecaprsv32wmstrict:$REP:2372:16200:steer14 \
  steer14agecaprsv32wmevac:$REP:2373:16200:steer14 \
  steer10agecaprsv32wmstrict:$CREP:2374:16200:steer10
"$HERE/evac_batch.sh" P \
  steer14pilotcaprsv32wmstrictevac:$REP:2371:7200:steer14 \
  steer14pilotcaprsv32wmstrict:$REP:2372:7200:steer14 \
  steer14pilotcaprsv32wmevac:$REP:2373:7200:steer14 \
  steer10pilotcaprsv32wmstrict:$CREP:2374:7200:steer10
