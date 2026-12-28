"""Isolated Windows pilot. No Hosting deployment, payment URL or private keys in web assets."""
import json, os, shutil, subprocess, sys, tempfile, zipfile, socket
from pathlib import Path

repo = Path(__file__).resolve().parents[1]
home = Path.home()
def run(*args, cwd=repo):
    subprocess.run(list(map(str,args)), cwd=cwd, check=True)

def find_sdk():
    roots = [repo.parent, home/'development', home/'sdk', home/'Downloads',
             Path('D:/Proyectos'), Path('D:/'), Path('C:/src'), Path('C:/dev'), Path('C:/')]
    cmd = shutil.which('flutter')
    candidates = [Path(cmd).parent.parent] if cmd else []
    if os.getenv('FLUTTER_ROOT'):
        candidates.insert(0,Path(os.environ['FLUTTER_ROOT']))
    for root in roots:
        if not root.is_dir(): continue
        for pattern in ('*flutter*','*nutri*','sdk*','tools','dev','src','sdks'):
            for item in root.glob(pattern):
                candidates.extend([item,item/'flutter'])
                candidates.extend(item.glob('*flutter*'))
                candidates.extend(item.glob('*/flutter'))
    for root in [Path('D:/Proyectos/NutriRC'),home/'Nutri-Dodo-LIVE',repo]:
        for config in [root/'.dart_tool/package_config.json',*root.glob('*/.dart_tool/package_config.json')]:
            if not config.is_file(): continue
            from urllib.parse import urlparse,unquote
            for package in json.loads(config.read_text(encoding='utf-8-sig'))['packages']:
                if package['name']=='flutter' and package['rootUri'].startswith('file:'):
                    candidates.append(Path(unquote(urlparse(package['rootUri']).path.lstrip('/'))).parent.parent)
    for sdk in candidates:
        info=sdk/'bin/cache/flutter.version.json'
        if not info.is_file() or not (sdk/'bin/flutter.bat').is_file(): continue
        try:
            data=json.loads(info.read_text(encoding='utf-8-sig'))
            v=data.get('flutterVersion') or data['frameworkVersion']
            if tuple(map(int,v.split('.'))) >= (3,50,3):
                print('Flutter',v,sdk,flush=True)
                return sdk/'bin'
        except (KeyError,ValueError): continue
    raise SystemExit('No encuentro Flutter 3.50.3 o superior. Indica su carpeta en FLUTTER_ROOT.')

def main():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1',18766))
    sdk=find_sdk()
    os.environ['PATH']=str(sdk)+os.pathsep+os.environ['PATH']
    run('node','scripts/nutri-preflight.cjs')
    source=json.loads((home/'Nutri-Dodo-LIVE/dart-defines-pending.json').read_text(encoding='utf-8-sig'))
    flags={k:source[k] for k in ('NUTRI_DODO_PRODUCT_ID','NUTRI_LICENSE_SERVICE_URL','NUTRI_LICENSE_PUBLIC_KEY_BASE64')}
    flags.update(NUTRI_LIVE_PILOT='true',NUTRI_ALLOW_LIVE_DODO='true',NUTRI_DODO_ENVIRONMENT='live',
                 NUTRI_PRODUCTION='false',NUTRI_DODO_CHECKOUT_URL='')
    root=Path('D:/Proyectos/NutriRC') if Path('D:/Proyectos/NutriRC').is_dir() else repo.parent
    with tempfile.TemporaryDirectory(prefix='pilot-',dir=root,ignore_cleanup_errors=True) as tmp:
        work=Path(tmp)
        archive=work/'src.zip'
        run('git','archive','--format=zip','-o',archive,'HEAD','assets','lib','tools','web','pubspec.yaml','pubspec.lock','firebase.json')
        with zipfile.ZipFile(archive) as z: z.extractall(work)
        (work/'pilot.json').write_text(json.dumps(flags),encoding='utf-8')
        run(sdk/'flutter.bat','pub','get',cwd=work)
        run(sdk/'dart.bat','run','tools/setup_sqlite_web.dart',cwd=work)
        run(sdk/'flutter.bat','build','web','--release','--no-web-resources-cdn','--pwa-strategy=none','--dart-define-from-file=pilot.json',cwd=work)
        run(sys.executable,'tools/build_web_pwa.py',cwd=work)
        js=(work/'build/web/main.dart.js').read_bytes()
        for value in [flags['NUTRI_LICENSE_PUBLIC_KEY_BASE64'],flags['NUTRI_DODO_PRODUCT_ID'],'18766']:
            if value.encode() not in js: raise SystemExit('Faltan parametros del piloto.')
        print('Solo piloto local. Se actualizara unicamente nutriLicense.',flush=True)
        run('powershell.exe','-NoProfile','-ExecutionPolicy','Bypass','-File',repo/'scripts/firebase-pilot.ps1','-BrowserPilot')
        print('Usa datos ficticios. Desactiva la instalacion antes de terminar. Ctrl+C para salir.',flush=True)
        run(sys.executable,'tools/serve_web_qa.py','--live-pilot',cwd=work)

if __name__=='__main__':
    try: main()
    except KeyboardInterrupt: pass
    except subprocess.CalledProcessError as err: sys.exit('Detenido: '+str(err.returncode))
