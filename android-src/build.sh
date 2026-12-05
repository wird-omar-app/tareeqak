set -e
cd ~/work
export JAVA_HOME=$(ls -d ~/work/jdk-17*); export PATH=$JAVA_HOME/bin:$PATH; BT=sdk/build-tools/34.0.0
rm -rf out && mkdir out
javac -encoding UTF-8 --release 8 -cp sdk/platforms/android-34/android.jar -d out src/app/wird/alarm/*.java 2>&1 | grep -v Note || true
$BT/d8 --lib sdk/platforms/android-34/android.jar --min-api 22 --output out $(find out -name '*.class')
rm -rf decnew/build build1.apk
java -jar apktool.jar b decnew -o build1.apk --aapt $BT/aapt2 2>&1 | tail -1
python3 - <<'PY'
import zipfile
src=zipfile.ZipFile('build1.apk'); out=zipfile.ZipFile('stage.apk','w')
for i in src.infolist():
    d=src.read(i.filename)
    comp=zipfile.ZIP_STORED if (i.filename=='resources.arsc' or i.filename.endswith(('.mp3','.mp4','.png')) or i.compress_type==0) else zipfile.ZIP_DEFLATED
    zi=zipfile.ZipInfo(i.filename,(2026,12,5,12,0,0)); zi.compress_type=comp; zi.external_attr=i.external_attr
    out.writestr(zi,d)
zi=zipfile.ZipInfo('classes3.dex',(2026,12,5,12,0,0)); zi.compress_type=zipfile.ZIP_DEFLATED
out.writestr(zi,open('out/classes.dex','rb').read()); out.close()
PY
rm -f aligned.apk tareeqak-lil-janna-v1.10.0.apk
$BT/zipalign -p -f 4 stage.apk aligned.apk
$BT/apksigner sign --ks wird2.keystore --ks-pass file:ks2.pw --key-pass file:ks2.pw --ks-key-alias wird2 --out tareeqak-lil-janna-v1.10.0.apk aligned.apk 2>&1 | grep -v WARNING || true
$BT/apksigner verify tareeqak-lil-janna-v1.10.0.apk && $BT/zipalign -c -p 4 tareeqak-lil-janna-v1.10.0.apk && echo BUILD_OK
