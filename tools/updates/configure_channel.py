"""Run in an isolated build checkout, before Godot export. Never accepts a private key."""
import argparse, json, re
from pathlib import Path
from urllib.parse import urlsplit
from cryptography.hazmat.primitives import serialization
from cryptography.hazmat.primitives.asymmetric import rsa

ROOT = Path(__file__).resolve().parents[2]

def configure(root, origins, public, rules, build, version):
    if not origins or not 0 < build < 2100000000 or not re.fullmatch(r'[0-9]+\.[0-9]+\.[0-9]+', version):
        raise ValueError('Supply a build code and numeric client version')
    if not re.fullmatch(r'[A-Za-z0-9_.-]{1,96}', rules):
        raise ValueError('Invalid rules version')
    for value in origins:
        u=urlsplit(value)
        if u.scheme!='https' or not u.hostname or u.username or u.password or u.query or u.fragment or any(c.isspace() for c in value):
            raise ValueError('HTTPS origin required without credentials or query')
    key=serialization.load_pem_public_key(public.read_bytes())
    if not isinstance(key,rsa.RSAPublicKey) or not 2048<=key.key_size<=8192:
        raise ValueError('Expected RSA public key')
    pem=key.public_bytes(serialization.Encoding.PEM,serialization.PublicFormat.SubjectPublicKeyInfo).decode()
    channel=root/'scripts/update/channel.gd'
    project=root/'project.godot'
    presets=root/'export_presets.cfg'
    text=channel.read_text(encoding='utf8')
    for field,value in [('ORIGINS',origins),('PUBLIC_KEY',pem),('RULES',rules),('BUILD',dict.fromkeys(['windows','android','web'],build))]:
        text,n=re.subn(r'(?m)^(const '+field+r'[^=]*= ).*$',lambda m:m[1]+json.dumps(value),text)
        if n!=1: raise ValueError('Unexpected channel schema')
    settings,n=re.subn(r'(?m)^config/version=.*$',f'config/version="{version}"',project.read_text(encoding='utf8'))
    if n!=1:raise ValueError('Missing project version')
    exports,n=re.subn(r'(?m)^version/code=.*$',f'version/code={build}',presets.read_text(encoding='utf8'))
    if n!=2:raise ValueError('Expected two Android presets')
    exports,n=re.subn(r'(?m)^version/name=.*$',f'version/name="{version}"',exports)
    if n!=2:raise ValueError('Expected two Android versions')
    for path,data in [(channel,text),(project,settings),(presets,exports)]:
        path.write_text(data,encoding='utf8',newline='\n')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--origin',action='append',required=True)
    parser.add_argument('--public',type=Path,required=True)
    parser.add_argument('--rules',required=True)
    parser.add_argument('--build',type=int,required=True)
    parser.add_argument('--version',required=True)
    a=parser.parse_args()
    configure(ROOT,a.origin,a.public,a.rules,a.build,a.version)
