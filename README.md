# sqlite-backupper

## Usage

```
sqlite-backupper - minial sqlite backup manager

Usage:
	sqlite-backupper [FLAGS...] path/to/input/db /path/to/output/dir

Flags:
	--keep, -k:  Number of backups to keep, defaults to 10
	--help, -h:  Print this help and exit
```

**Example**:
```bash
docker run -ti --rm -v `pwd`:/pwd {{ oci_repo }} /sqlite-backupper path/to/db path/to/backup/dir
```
