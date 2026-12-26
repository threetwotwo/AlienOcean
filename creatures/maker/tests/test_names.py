"""Every name a function reads from its module stands there. A build runs for a quarter of an hour, and some lines (a near skin's bake, a style's own step) run in no quick test: a name an edit had taken away
stopped a build after six minutes (25 Dec 2026)."""
import builtins, dis, importlib, pathlib, pkgutil, types

import creature_maker


def _missing(mod):
    """names read as the module's own in any of its functions, that neither the module nor python has"""
    out = set()

    def walk(code):
        for i in dis.get_instructions(code):
            if i.opname == 'LOAD_GLOBAL' and not hasattr(builtins, i.argval) and i.argval not in vars(mod): out.add(f'{mod.__name__}: {i.argval} ({code.co_name})')
        for c in code.co_consts:
            if isinstance(c, types.CodeType): walk(c)
    walk(compile(pathlib.Path(mod.__file__).read_text(), mod.__file__, 'exec')); return out


def test_every_name_is_there():
    miss, read = set(), 0
    for m in pkgutil.walk_packages(creature_maker.__path__, 'creature_maker.'):
        if '.blender' in m.name or m.name.endswith('__main__'): continue      # (they run inside Blender's python)
        try: mod = importlib.import_module(m.name)
        except ImportError: continue
        miss |= _missing(mod); read += 1
    assert read > 25 and not miss, (read, sorted(miss))


def test_it_finds_one(tmp_path):      # planted
    f = tmp_path / 'm.py'; f.write_text('def f(x):\n    return x * fine\n'); m = types.ModuleType('m'); m.__file__ = str(f); assert _missing(m) == {'m: fine (f)'}
