"""Compare exact x86 thunk jump sites with objtool relocation records."""
from pathlib import Path
from subprocess import check_output

for abi in (44, 48):
    for variant, mode in [('baseline','standard'), ('debian','standard'),
                          ('z840.2','standard'), ('z840.2','msi')]:
        ko = Path(__file__).parent / 'build' / variant / f'7.0.0-{abi}-generic' / mode / 'wl.ko'
        targets, sites = set(), set()
        section = ''
        for line in check_output(['readelf', '-rW', ko], text=True).splitlines():
            if line.startswith('Relocation section'):
                section = line.split("'")[1].removeprefix('.rela')
            elif '__x86_return_thunk ' in line:
                targets.add((section, int(line.split()[0], 16)-1))
            elif section == '.return_sites' and 'R_X86_64_PC32' in line:
                fields = line.split()
                sites.add((fields[4], int(fields[-1], 16)))
        print(abi, variant, mode, 'covered', len(targets & sites), 'of', len(targets))
        if not targets or (variant == 'z840.2' and targets != sites):
            raise SystemExit('Unexpected thunk metadata')
