import pathlib,zipfile,os,hashlib,shutil,json
root=pathlib.Path('flutter/build/app/outputs/flutter-apk')
files=list(root.glob('*release*.apk'))
if len(files)!=1:raise SystemExit(f'Expected one universal APK, got {len(files)}')
apk=files[0]
with zipfile.ZipFile(apk) as z:
    for abi in ['armeabi-v7a','arm64-v8a','x86_64']:
        if f'lib/{abi}/librustdesk.so' not in z.namelist():raise SystemExit(f'Missing ABI {abi}')
out=pathlib.Path('android-output');out.mkdir(exist_ok=True)
suffix='' if os.environ.get('KEYSTORE') else '-unsigned'
for target in ['Android','TV']:shutil.copyfile(apk,out/f'JOGATEC-{target}{suffix}.apk')
(out/'BUILD-STATUS.json').write_text(json.dumps({'application_id':'com.jogatec.remotesupport','persistent_signing':bool(os.environ.get('KEYSTORE')),'abis':['armeabi-v7a','arm64-v8a','x86_64'],'tv_apk_is_identical':True,'physical_tv_tested':False},indent=2))
shutil.copyfile('LICENCE',out/'LICENSE-AGPL.txt')
(out/'SHA256SUMS.txt').write_text('\n'.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name for p in sorted(out.iterdir()) if p.is_file()))
