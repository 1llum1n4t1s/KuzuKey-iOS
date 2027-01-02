#!/bin/bash
set -uo pipefail

if [ $# -lt 4 ]; then
  echo "usage: $0 <simulator-id> <device-type> <runtime-id> <limit-seconds> <xcodebuild arguments...>" >&2
  exit 64
fi

device_id=$1
device_type=$2
runtime=$3
limit=$4
shift 4

with_limit() {
  perl -e 'alarm shift; exec @ARGV or exit 127' "$@"
}

mkdir -p TestResults
for attempt in 1 2; do
  with_limit 360 xcrun simctl bootstatus "$device_id" -b
  status=$?
  if [ "$status" -eq 0 ]; then
    : > "TestResults/tests-$attempt.log"
    tail -n +1 -f "TestResults/tests-$attempt.log" &
    follower=$!
    with_limit "$limit" xcodebuild test-without-building "$@" \
      -destination "platform=iOS Simulator,id=$device_id" \
      -resultBundlePath "TestResults/tests-$attempt.xcresult" > "TestResults/tests-$attempt.log" 2>&1
    status=$?
    sleep 2
    kill "$follower"
    wait "$follower" 2>/dev/null
  fi
  if [ "$status" -ne 142 ] || [ "$attempt" -eq 2 ] || grep -qE "Test run started|Test Case .* started" "TestResults/tests-$attempt.log" 2>/dev/null; then
    exit "$status"
  fi
  echo "::warning::シミュレータが時間内に応答しなかったため、作り直してもう一度だけ実行します。"
  with_limit 120 xcrun simctl shutdown "$device_id"
  with_limit 120 xcrun simctl delete "$device_id"
  device_id=$(with_limit 120 xcrun simctl create "kuzukey-ci-retry" "$device_type" "$runtime") || exit 1
done
