import argparse,base64,json,os,pathlib,subprocess,getpass
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PrivateKey
from cryptography.hazmat.primitives import serialization

def main():
    p=argparse.ArgumentParser();p.add_argument('command',choices=['keygen','sign']);p.add_argument('--private',required=True);p.add_argument('--public');p.add_argument('--input');p.add_argument('--output');a=p.parse_args()
    private=pathlib.Path(a.private).resolve()
    repo=pathlib.Path(__file__).resolve().parents[2]
    if private.is_relative_to(repo):raise SystemExit('Keep the private key outside the repository')
    if a.command=='keygen':
        if not a.public:raise SystemExit('--public is required')
        if pathlib.Path(a.public).exists():raise SystemExit('Refusing to replace an existing public key')
        key=Ed25519PrivateKey.generate()
        raw=key.private_bytes(serialization.Encoding.PEM,serialization.PrivateFormat.PKCS8,serialization.NoEncryption())
        fd=os.open(private,os.O_WRONLY|os.O_CREAT|os.O_EXCL,0o600)
        with os.fdopen(fd,'wb') as f:f.write(raw)
        if os.name=='nt':
            subprocess.run(['icacls',str(private),'/inheritance:r','/grant:r',getpass.getuser()+':(F)'],check=True,stdout=subprocess.DEVNULL)
        pub=key.public_key().public_bytes(serialization.Encoding.Raw,serialization.PublicFormat.Raw)
        with pathlib.Path(a.public).open('x') as f:f.write(base64.b64encode(pub).decode()+'\n')
        print('Created signing key; protect the private file with user-only ACLs and an offline backup.')
    else:
        if not a.input or not a.output:raise SystemExit('--input and --output are required')
        payload=pathlib.Path(a.input).read_bytes();m=json.loads(payload)
        if m.get('app')!='JogatecRemote' or m.get('schema_version')!=1:raise SystemExit('Invalid JOGATEC manifest')
        key=serialization.load_pem_private_key(private.read_bytes(),password=None)
        if not isinstance(key,Ed25519PrivateKey):raise SystemExit('Ed25519 required')
        pathlib.Path(a.output).write_text(json.dumps({'payload':base64.b64encode(payload).decode(),'signature':base64.b64encode(key.sign(payload)).decode()},indent=2))
if __name__=='__main__':main()
