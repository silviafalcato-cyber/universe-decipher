#!/bin/bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb logcat -c
adb shell pm grant pt.codigosdaalma.universe_decipher android.permission.CAMERA
adb shell pm grant pt.codigosdaalma.universe_decipher android.permission.RECORD_AUDIO
adb shell monkey -p pt.codigosdaalma.universe_decipher -c android.intent.category.LAUNCHER 1
sleep 25
adb shell pidof pt.codigosdaalma.universe_decipher > pid.txt || echo "SEM PROCESSO (a app fechou)" > pid.txt
adb logcat -d > logcat.txt
echo "=== PID ===" >> logcat.txt
cat pid.txt >> logcat.txt
echo "######## INICIO DIAGNOSTICO ########"
cat pid.txt
grep -nE "AndroidRuntime|FATAL|F DEBUG|signal [0-9]+|UnsatisfiedLink|Exception|flutter|mlkit|MlKit|Process .* has died|crash" logcat.txt | head -80
echo "######## FIM DIAGNOSTICO ########"
