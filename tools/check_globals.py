"""Static check: names read as globals that nothing defines.

    python3 tools/check_globals.py            (needs: pip install lupa)

A local used outside the block that declares it (a line pasted after a function's `end`) compiles fine and reads as a
global: nil in the game, and the file stops loading there. The offline mocks hand back a stand-in for unknown globals,
so they never notice. This compiles every Lua file to Lua 5.1 bytecode and lists each global that is read but is
neither set anywhere in the add-on, nor the game's (a capital letter, C_..., or a known lowercase name), nor Lua's own.
Exit code 1 when it finds one.
"""
import os, struct, sys
import lupa.lua51 as L

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SKIP_DIRS = {".git", "tests", "tools"}
# generated or third-party files: checked for syntax by the tests, too big or not ours to lint here
SKIP_PREFIX = ("Untamed_Routes/Nav/", "Untamed_Routes/Data/")

LUA = set("""assert collectgarbage dofile error getfenv getmetatable ipairs load loadfile loadstring module next pairs pcall
print rawequal rawget rawset require select setfenv setmetatable tonumber tostring type unpack xpcall string table math
coroutine os io debug bit newproxy gcinfo""".split())
# the game's lowercase globals (aliases of the Lua library and a few functions of its own)
WOW = set("""abs acos asin atan atan2 ceil cos deg exp floor fmod frexp ldexp log log10 max min mod rad random sin sqrt tan
format gmatch gsub strbyte strchar strfind strlen strlower strmatch strrep strrev strsub strupper strtrim strsplit
strjoin strconcat strsplittable strlenutf8 strcmputf8i tinsert tremove tContains tInvert tIndexOf tFilter wipe sort
getn foreach foreachi date time difftime debugstack debuglocals debugprofilestart debugprofilestop geterrorhandler
seterrorhandler hooksecurefunc issecure issecurevariable securecall securecallfunction secureexecuterange forceinsecure
scrub tostringall strtrim nop issecretvalue canaccessvalue canaccesstable canaccesssecrets hasanysecretvalues
secretwrap scrubsecretvalues issecrettable mapvalues dropsecretaccess addframetext loadstring_untainted
fastrandom securecallmethod pcallwithenv xpcallwithenv""".split())


def protos(code):
    """Yield (name, line, is_set) for every global access in a compiled Lua 5.1 chunk."""
    pos = 12
    size_t = code[8]
    int_sz = code[7]
    ifmt, sfmt = "<i" if int_sz == 4 else "<q", "<I" if size_t == 4 else "<Q"

    def rint():
        nonlocal pos
        v = struct.unpack_from(ifmt, code, pos)[0]
        pos += int_sz
        return v

    def rstr():
        nonlocal pos
        n = struct.unpack_from(sfmt, code, pos)[0]
        pos += size_t
        s = code[pos:pos + n - 1].decode("latin-1") if n else None
        pos += n
        return s

    out = []

    def func():
        nonlocal pos
        rstr(); rint(); rint()
        pos += 4
        n = rint()
        ins = struct.unpack_from("<%dI" % n, code, pos)
        pos += 4 * n
        consts = []
        for _ in range(rint()):
            t = code[pos]; pos += 1
            if t == 1: pos += 1; consts.append(None)
            elif t == 3: pos += 8; consts.append(None)
            elif t == 4: consts.append(rstr())
            else: consts.append(None)
        for _ in range(rint()): func()
        nl = rint()
        lines = struct.unpack_from("<%di" % nl, code, pos)
        pos += 4 * nl
        for _ in range(rint()): rstr(); rint(); rint()
        for _ in range(rint()): rstr()
        for pc, i in enumerate(ins):
            op = i & 0x3F
            if op in (5, 7):
                out.append((consts[i >> 14], lines[pc] if pc < len(lines) else 0, op == 7))

    func()
    return out


def main():
    lua = L.LuaRuntime(encoding=None)
    dump = lua.eval("function(src, name) local f, err = loadstring(src, name); if not f then return nil, err end; return string.dump(f) end")
    reads, sets, bad_syntax = [], set(), []
    for base, dirs, files in os.walk(ROOT):
        dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
        for fn in files:
            if not fn.endswith(".lua"): continue
            path = os.path.join(base, fn)
            rel = os.path.relpath(path, ROOT).replace(os.sep, "/")
            if rel.startswith(SKIP_PREFIX): continue
            src = open(path, "rb").read()
            if src.startswith(b"\xef\xbb\xbf"): src = src[3:]
            res = dump(src, ("@" + rel).encode())
            if isinstance(res, tuple):
                bad_syntax.append("%s: %s" % (rel, res[1].decode("latin-1")))
                continue
            for name, line, is_set in protos(res):
                if is_set: sets.add(name)
                else: reads.append((rel, line, name))
    found = {}
    for rel, line, name in reads:
        if name in sets or name in LUA or name in WOW: continue
        if not name[:1].islower(): continue          # the game's API and constants start with a capital (or _)
        found.setdefault((rel, name), []).append(line)
    for msg in bad_syntax: print("SYNTAX", msg)
    for (rel, name), lines in sorted(found.items()):
        print("%s:%s  %s is not defined anywhere" % (rel, ",".join(str(l) for l in sorted(set(lines))[:6]), name))
    if found or bad_syntax:
        print("FAIL: %d undefined name(s)" % len(found))
        sys.exit(1)
    print("PASS: no undefined lowercase globals in %d reads" % len(reads))


main()
