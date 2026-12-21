#!/usr/bin/env python3
"""Turn the Rojo tree into Luau chunks that recreate every script in Roblox Studio.

Use when Rojo can't sync (cloud agents, no `rojo serve` on the PC). Each chunk is passed to the
Studio MCP `execute_luau` (datamodel_type "Edit"). Comment-only lines are dropped to keep chunks small.

    python3 -I tools/studio_sync.py [--files src/client/Hud.luau ...] [--max 40000] OUTDIR
"""
import argparse, json, os, re

MAPPING = [("src/server", "ServerScriptService", "Server"),
           ("src/client", "StarterPlayer.StarterPlayerScripts", "Client"),
           ("src/shared", "ReplicatedStorage", "Shared")]

HEADER = '''local function svc(p) local s=game for seg in string.gmatch(p,"[^%.]+") do s=s:FindFirstChild(seg) or game:GetService(seg) end return s end
local function put(sp, path, cls, src)
  local parent=svc(sp)
  for i,seg in ipairs(path) do
    local ex=parent:FindFirstChild(seg)
    if i==#path then
      if ex and ex.ClassName~=cls then local n=Instance.new(cls) n.Name=seg for _,c in ex:GetChildren() do c.Parent=n end ex:Destroy() ex=n n.Parent=parent end
      if not ex then ex=Instance.new(cls) ex.Name=seg ex.Parent=parent end
      ex.Source=src
    elseif not ex then ex=Instance.new("Folder") ex.Name=seg ex.Parent=parent end
    parent=ex
  end
end
'''

def strip(src):
    lines = [l for l in src.split("\n") if not (l.strip().startswith("--") and not l.strip().startswith("--!"))]
    return re.sub(r"\n\s*\n+", "\n", "\n".join(lines))

def items(root, only):
    out = []
    for fs, svc, base in MAPPING:
        top = os.path.join(root, fs)
        for dp, _, fn in os.walk(top):
            for f in sorted(fn):
                if not f.endswith(".luau"):
                    continue
                p = os.path.join(dp, f)
                rel = os.path.relpath(p, root).replace("\\", "/")
                if only and rel not in only:
                    continue
                parts = os.path.relpath(p, top).replace("\\", "/").split("/")
                name = parts[-1]
                if name.endswith(".server.luau"): cls, n = "Script", name[:-12]
                elif name.endswith(".client.luau"): cls, n = "LocalScript", name[:-12]
                else: cls, n = "ModuleScript", name[:-5]
                path = [base] + parts[:-1] + ([] if n == "init" else [n])
                src = strip(open(p, encoding="utf-8").read())
                assert "]=====]" not in src, rel
                out.append((svc, path, cls, src, rel))
    out.sort(key=lambda x: (x[0], len(x[1])))  # containers (init files) before children
    return out

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("outdir")
    ap.add_argument("--root", default=".")
    ap.add_argument("--files", nargs="*", default=[])
    ap.add_argument("--max", type=int, default=40000)
    a = ap.parse_args()
    os.makedirs(a.outdir, exist_ok=True)
    chunks, cur, size = [], [], 0
    for it in items(a.root, set(a.files)):
        if cur and size + len(it[3]) > a.max:
            chunks.append(cur); cur, size = [], 0
        cur.append(it); size += len(it[3])
    if cur:
        chunks.append(cur)
    for i, c in enumerate(chunks):
        body = "".join('put(%s,{%s},%s,[=====[%s]=====])\n' % (json.dumps(s), ",".join(json.dumps(x) for x in p), json.dumps(cl), src) for s, p, cl, src, _ in c)
        with open(os.path.join(a.outdir, f"chunk{i}.luau"), "w", encoding="utf-8") as fh:
            fh.write(HEADER + body + f'return "ok chunk{i}: {", ".join(r for *_, r in c)}"\n')
        print(f"chunk{i}.luau", sum(len(x[3]) for x in c), [r for *_, r in c])

if __name__ == "__main__":
    main()
