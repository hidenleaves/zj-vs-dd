from pathlib import Path
import hashlib,json,sys
from cryptography.hazmat.primitives import serialization,hashes
from cryptography.hazmat.primitives.asymmetric import padding
base=Path(sys.argv[1])
key=serialization.load_pem_public_key(Path(sys.argv[2]).read_bytes())
data=(base/"release.json").read_bytes()
key.verify((base/"release.json.sig").read_bytes(),data,padding.PKCS1v15(),hashes.SHA256())
plan=json.loads(data)
apk=plan['platforms']['android']
if plan['schema']!=1 or apk['kind']!='apk' or plan['sequence']<=0:
    raise ValueError("schema")
check=hashlib.sha256()
size=0
for block in apk['chunks']:
    sha=block['sha256']
    if len(sha)!=64 or not all(x in '0123456789abcdef' for x in sha):
        raise ValueError("invalid digest")
    b=(base/'chunks'/sha).read_bytes()
    if len(b)!=block['size'] or not 0<len(b)<=2097152 or hashlib.sha256(b).hexdigest()!=sha:
        raise ValueError(sha)
    check.update(b)
    size+=len(b)
if check.hexdigest()!=apk['sha256'] or size!=apk['size']:
    raise ValueError("APK")
print(plan['sequence'],plan['version'],apk['build'],plan['mandatory'],len(apk['chunks']),size,check.hexdigest())
