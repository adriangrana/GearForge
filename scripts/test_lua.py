"""Run addon regression scripts in isolated Lua 5.1 runtimes (development only)."""
import os
from pathlib import Path
import sys

from lupa.lua51 import LuaRuntime


def main():
    root = Path(__file__).resolve().parents[1]
    os.chdir(root)
    runtime = LuaRuntime()
    assert runtime.eval("_VERSION") == "Lua 5.1"
    for source in sorted((root / "addon" / "GearForge").glob("*.lua")):
        runtime.execute("assert(loadfile(...))", source.as_posix())
    tests = [Path(name) for name in sys.argv[1:]] or sorted(Path("tests").glob("test_*.lua"))
    for test in tests:
        print(f"Lua 5.1: {test}", flush=True)
        LuaRuntime().execute("assert(loadfile(...))()", test.as_posix())
    print(f"{len(tests)} Lua scripts passed; all addon modules compile on Lua 5.1.")


if __name__ == "__main__":
    main()