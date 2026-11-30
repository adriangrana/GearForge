"""Reproduce the compact raw spell subset from the exact pinned Go source blob."""
import argparse
import hashlib
import re
from pathlib import Path

BLOB = "c531a945d950386bc3b1ff637e32c0a44b59b61c"
ROOT = Path(__file__).resolve().parents[1]
def num(line, key):
    match = re.search(r"(?:^|[ {,])"+key+r": (-?(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+-]?\d+)?)(?=[, }])", line)
    return match.group(1) if match else "0"
def extract(raw):
    digest = hashlib.sha1(f"blob {len(raw)}\0".encode()+raw).hexdigest()
    if digest != BLOB:
        raise ValueError("Unexpected upstream blob")
    rows = re.split(r"\n\t(?=\{ID: \d+, Name: )", raw.decode().split("var generatedCurves")[0])[1:]
    result, seen = [], set()
    for row in rows:
        lines = row.splitlines()
        head = lines[0]
        sid = int(num(head,"ID"))
        if sid<=0 or sid in seen: raise ValueError("Invalid spell id")
        seen.add(sid)
        effects = [line for line in lines if re.match(r"^\t\t\t\{ID: \d+, SpellID: ",line)]
        direct = [line for line in effects if re.search(r"Type: dbcenums\.E_(SCHOOL_DAMAGE|HEAL)(?=[, }])",line)]
        if len(direct)!=1: continue
        effect=direct[0]
        if int(num(effect,"SpellID"))!=sid: raise ValueError("Wrong effect owner")
        target=re.search(r"Target: \[2\]dbcenums\.ImplicitTarget\{(\d+), (\d+)\}",effect)
        if int(num(head,"School")) not in (2,4,8,16,32,64) or not target or target.groups()!=("6","0") or "E_SCHOOL_DAMAGE" not in effect:
            continue
        values=[num(head,"School"),num(head,"SpellLevel")]+[num(effect,k) for k in ("BaseLevel","MaxLevel","BasePoints","PPL","SPCoef","APCoef","Variance")]+[num(head,k) for k in ("CastTimeMs","GCDMs","CooldownMs")]+[str(len(effects))]
        result.append(f"    [{sid}]={{{','.join(values)}}},")
    if len(seen)!=8562 or len(result)!=511: raise ValueError("Unexpected coverage")
    return result
if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("source",type=Path)
    p.add_argument("--output",type=Path,default=ROOT/"addon/GearForge/DirectSpellData.lua")
    a=p.parse_args()
    lines=extract(a.source.read_bytes())
    header=f"-- Generated subset of WoWSims Forever v1.0.19 spell store; see THIRD_PARTY_WOWSIMS.txt.\n-- Source blob: {BLOB}. 511 records; raw direct magical damage components only.\n-- Columns: school mask, required level, base level, cap, base points, per-level, SP coefficient,\n-- AP coefficient, variance, base cast ms, GCD ms, cooldown ms, effect count.\nlocal _,ns=...\nns.DirectSpellData={{\n"
    a.output.write_text(header+"\n".join(lines)+"\n}\n",encoding="utf-8")
