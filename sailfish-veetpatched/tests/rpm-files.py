"""Takes named files out of an RPM, with nothing but Python (no rpm, cpio).

    python3 -I rpm-files.py PACKAGE.rpm OUTDIR path/in/package ...

Each file named lands in OUTDIR under its own name (its basename). The
payload may be gzip, xz or zstd; zstd needs Python 3.14, the zstandard
module (pip install zstandard) or the zstd command.
"""
import gzip
import lzma
import os
import shutil
import struct
import subprocess
import sys


def payload(data):
    def header_end(offset, pad):
        if data[offset:offset + 4] != b'\x8e\xad\xe8\x01':
            sys.exit('not an RPM header at %d' % offset)
        entries, size = struct.unpack('>II', data[offset + 8:offset + 16])
        end = offset + 16 + entries * 16 + size
        return (end + 7) & ~7 if pad else end
    if data[:4] != b'\xed\xab\xee\xdb':
        sys.exit('not an RPM')
    return data[header_end(header_end(96, True), False):]


def unzstd(blob):
    try:
        from compression import zstd
        return zstd.decompress(blob)
    except ImportError:
        pass
    try:
        import zstandard
        return zstandard.ZstdDecompressor().decompress(blob, max_output_size=1 << 31)
    except ImportError:
        pass
    if shutil.which('zstd'):
        return subprocess.run(['zstd', '-dc'], input=blob, stdout=subprocess.PIPE, check=True).stdout
    sys.exit('the package is zstd-compressed: pip install zstandard (or install zstd)')


def unpack(blob):
    if blob[:2] == b'\x1f\x8b':
        return gzip.decompress(blob)
    if blob[:6] == b'\xfd7zXZ\x00':
        return lzma.decompress(blob)
    if blob[:4] == b'\x28\xb5\x2f\xfd':
        return unzstd(blob)
    sys.exit('unknown payload compression')


def files(archive):
    """(name, mode, data) for each entry of a newc cpio archive."""
    i = 0
    while True:
        if archive[i:i + 6] not in (b'070701', b'070702'):
            sys.exit('bad cpio entry at %d' % i)
        fields = [int(archive[i + 6 + 8 * k:i + 14 + 8 * k], 16) for k in range(13)]
        mode, size, namesize = fields[1], fields[6], fields[11]
        name = archive[i + 110:i + 110 + namesize - 1].decode()
        i = (i + 110 + namesize + 3) & ~3
        data = archive[i:i + size]
        i = (i + size + 3) & ~3
        if name == 'TRAILER!!!':
            return
        yield name, mode, data


def main():
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    rpm, out, wanted = sys.argv[1], sys.argv[2], set(p.lstrip('/') for p in sys.argv[3:])
    with open(rpm, 'rb') as f:
        archive = unpack(payload(f.read()))
    os.makedirs(out, exist_ok=True)
    for name, mode, data in files(archive):
        name = name.lstrip('./')
        if name in wanted and (mode & 0o170000) == 0o100000:
            with open(os.path.join(out, os.path.basename(name)), 'wb') as f:
                f.write(data)
            wanted.discard(name)
    if wanted:
        sys.exit('not in the package: ' + ', '.join(sorted(wanted)))


main()
