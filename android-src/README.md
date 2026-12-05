Native alarm layer for the Android build (package app.wird.tareeqak2, v1.10.0).

alarm/*.java   AlarmManager.setAlarmClock scheduler, receiver, foreground adhan service, boot/time receiver, JS bridge (window.AdhanAlarm)
www/native.js  web side: schedules the alarms, status + test dialog
build.sh       how the APK was assembled: apktool-decoded v1.9.1 + these classes as classes3.dex, zipalign, apksigner

The signing key is NOT in this repo. Keep it somewhere private: an APK signed with another key cannot update an installed one.
