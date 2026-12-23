#!/usr/bin/env bash
set -euo pipefail

adb wait-for-device
adb install -r build/app/outputs/flutter-apk/app-debug.apk

nohup appium --address 127.0.0.1 --port 4723 --log /tmp/appium.log > /tmp/appium_stdout.log 2>&1 &
APPIUM_READY=0
for i in $(seq 1 30); do
  if curl -fsS http://127.0.0.1:4723/status >/dev/null; then
    echo "Appium server ready on attempt $i."
    APPIUM_READY=1
    break
  fi
  sleep 2
done

if [ "$APPIUM_READY" -ne 1 ]; then
  echo "ERROR: Appium server did not become ready in time."
  cat /tmp/appium_stdout.log || true
  exit 1
fi

curl -fsS http://127.0.0.1:4723/status
echo ""
python qa_automation/run_all_tests.py --env=staging --suite=mobile --output-dir=qa_automation/reports/android_appium
