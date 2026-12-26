#!/bin/bash
set -euo pipefail
if [[ $# == 1 && ( $1 == --delta-format || $1 == --assets-format ) ]]; then
    exec runuser -u zjdd-android -- /usr/bin/python3 /opt/zjdd-android/mirror.py "$1"
fi
[[ $# == 3 && $1 =~ ^[1-9][0-9]{0,9}$ && $2 =~ ^[0-9a-f]{32}$ && $3 =~ ^[0-9a-f]{64}$ ]] || exit 2
cd /opt/zjdd-android
exec 8>/run/zjdd-android-upload.lock
flock -n 8
/usr/bin/python3 - "$@" <<'PY'
from pathlib import Path
import hashlib, re, shutil, subprocess, sys, tarfile, tempfile, os, stat, json
sequence, suffix, expected = sys.argv[1:]
incoming=Path('upload-'+sequence+'-'+suffix+'.tar')
# 1 GiB APK + up to five 64 MiB patches + one 65 MiB media ZIP, manifests and tar headers.
if not stat.S_ISREG(incoming.lstat().st_mode) or incoming.stat().st_size > 1450*1024*1024:
    raise ValueError("Invalid archive")
with incoming.open("rb") as f:
    if hashlib.file_digest(f,"sha256").hexdigest()!=expected:
        raise ValueError("Transfer interrupted")
with tempfile.TemporaryDirectory(dir='/opt/zjdd-android') as tmp:
    seed=Path(tmp)
    seed.chmod(0o755)
    (seed/'chunks').mkdir(mode=0o755)
    with tarfile.open(incoming,"r:") as archive:
        for item in archive:
            if not item.isfile() or not re.fullmatch(r'release\.json(?:\.sig)?|chunks/[0-9a-f]{64}',item.name) or not 0 < item.size <= 2097152:
                raise ValueError("Unexpected upload")
            path=seed/item.name
            with archive.extractfile(item) as inp, path.open('xb') as out:
                shutil.copyfileobj(inp,out)
            path.chmod(0o644)
    if str(json.loads((seed/'release.json').read_bytes())['sequence']) != sequence:
        raise ValueError("Sequence mismatch")
    subprocess.run(['systemctl','stop','zjdd-android.service'],check=True)
    subprocess.run(['runuser','-u','zjdd-android','--','/usr/bin/python3','/opt/zjdd-android/mirror.py','--source-dir',tmp],check=True)
    if os.readlink('/var/lib/zjdd-android/current')!='versions/'+sequence:
        raise ValueError("Not activated")
    incoming.unlink()
PY
