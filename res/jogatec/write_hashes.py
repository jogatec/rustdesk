import hashlib,pathlib,sys
root=pathlib.Path(sys.argv[1])
(root/'SHA256SUMS.txt').write_text('\n'.join(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name for p in sorted(root.iterdir()) if p.is_file() and p.name!='SHA256SUMS.txt')+'\n')
