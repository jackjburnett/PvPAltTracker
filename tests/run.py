"""Run each Lua suite in an independent 5.1 VM from the repository root."""
import os
import sys
from pathlib import Path

os.chdir(Path(__file__).resolve().parents[1])
sys.path.insert(0, str(Path(".luaenv").resolve()))
from lupa.lua51 import LuaRuntime

files = sorted(Path("src").glob("*.lua"))
for file in files:
    LuaRuntime().compile(file.read_bytes(), name=str(file))
print(f"Lua 5.1 syntax OK ({len(files)} modules)", flush=True)
suites = [Path("tests", s + ".lua") for s in sys.argv[1:]] or sorted(Path("tests").glob("*.lua"))
for suite in suites:
    print(suite, flush=True)
    LuaRuntime().execute(suite.read_bytes(), name=str(suite))
