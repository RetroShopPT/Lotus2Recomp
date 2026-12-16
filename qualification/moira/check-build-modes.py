#!/usr/bin/env python3
"""Asset-free Makefile mode checks: never mix Moira and classic objects."""
import pathlib
import subprocess
import tempfile
root = pathlib.Path(__file__).resolve().parents[2]
# Variable-only Make evaluation: no generated files, compilation or disk media.
rule = 'cpu-mode-inspect: ; @printf "%s\\n%s\\n%s\\n" "$(PREVIEW_CORE_OBJECT)" "$(PREVIEW_EXECUTABLE)" "$(MOIRA_SWIFT_FLAGS)"'
def mode(moira):
    # macOS ships an older Make without --eval. Inject only a temporary
    # inspection target; never modify the project Makefile to run this test.
    with tempfile.TemporaryDirectory(prefix='lotus-backend-mode-') as tmp:
        wrapper = pathlib.Path(tmp) / 'inspect.mk'
        wrapper.write_text(f'include {root / "Makefile"}\n{rule}\n')
        p = subprocess.run(['make', '--no-print-directory', '-s', '-f', str(wrapper),
                            'ARK_SOURCE=qualification/ark-consumer', f'MOIRA={moira}',
                            'cpu-mode-inspect'], cwd=root, text=True, capture_output=True)
        if p.returncode:
            raise AssertionError(f'make failed: {p.stderr}')
        return p.stdout.splitlines()

ordinary, research = mode(0), mode(1)
assert ordinary == ['build/lotus_preview_ark.o', 'build/InteractivePreviewARK', '']
assert research == ['build/lotus_preview_ark.moira.o', 'build/InteractivePreviewARKMoira', '-D LOTUS_MOIRA_UI']
assert ordinary[0] != research[0] and ordinary[1] != research[1]
# A Moira build without ARK must fail before any compiler is invoked.
with tempfile.TemporaryDirectory(prefix='lotus-backend-unsupported-') as tmp:
    wrapper = pathlib.Path(tmp) / 'inspect.mk'
    wrapper.write_text(f'include {root / "Makefile"}\n{rule}\n')
    p = subprocess.run(['make', '--no-print-directory', '-s', '-f', str(wrapper),
                        'ARK_SOURCE=', 'MOIRA=1', 'cpu-mode-inspect'],
                       cwd=root, text=True, capture_output=True)
    assert p.returncode != 0 and 'MOIRA requires ARK_SOURCE' in p.stderr
stage = (root/'qualification/moira/stage-research-app.sh').read_text()
assert 'build/InteractivePreviewARKMoira' in stage
assert " _lotus_moira_step" in stage
print('PASS: backend object, Swift binary, compile flags and package staging are isolated')
