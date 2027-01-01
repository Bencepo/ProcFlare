#!/usr/bin/env python3
"""Writes ProcData.lua and ConsData.lua from the WoW Forever client's data tables (CSV exports).

    python3 tools/gendata.py <folder with the CSV files> [output folder, default: the repo]

The files are named <Table>.<build>.csv; the build is taken from SpellName's file name. Never edit the two
Lua files by hand: corrections go into the hand lists here (SCRIPTED, MAN) or into ConsKind.lua.
"""
import collections
import csv
import glob
import os
import sys

if len(sys.argv) < 2:
    sys.exit(__doc__)
SRC = sys.argv[1]
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FOUND = sorted(glob.glob(os.path.join(glob.escape(SRC), 'SpellName.*.csv')))
if not FOUND:
    sys.exit('no SpellName.<build>.csv in ' + SRC)
BUILD = os.path.basename(FOUND[-1])[len('SpellName.'):-len('.csv')]

# ---- tables
def T(n): return list(csv.DictReader(open(os.path.join(SRC,'%s.%s.csv'%(n,BUILD)),encoding='utf-8-sig')))
I=lambda v:int(float(v or 0))
name={I(r['ID']):r['Name_lang'] for r in T('SpellName')}
durs={I(r['ID']):I(r['Duration']) for r in T('SpellDuration')}
misc={}
for r in T('SpellMisc'):
    if I(r['DifficultyID'])==0: misc[I(r['SpellID'])]=r
def dur(s):
    r=misc.get(s); return durs.get(I(r['DurationIndex']),0)/1000 if r else 0
eff=collections.defaultdict(list)
for r in T('SpellEffect'):
    if I(r['DifficultyID'])==0:
        eff[I(r['SpellID'])].append(dict(i=I(r['EffectIndex']),e=I(r['Effect']),a=I(r['EffectAura']),t=I(r['EffectTriggerSpell']),bp=float(r['EffectBasePointsF'] or 0),m=I(r['EffectMiscValue_0']),t0=I(r['ImplicitTarget_0']),t1=I(r['ImplicitTarget_1']),p=I(r['EffectAuraPeriod'])))
opt={I(r['SpellID']):r for r in T('SpellAuraOptions') if I(r['DifficultyID'])==0}
clsset={I(r['SpellID']):I(r['SpellClassSet']) for r in T('SpellClassOptions')}
item={I(r['ID']):r for r in T('Item')}
ie={I(r['ID']):r for r in T('ItemEffect')}
itemfx=collections.defaultdict(list)
for r in T('ItemXItemEffect'):
    x=ie.get(I(r['ItemEffectID']))
    if x: itemfx[I(r['ItemID'])].append((I(x['TriggerType']),I(x['SpellID']),I(x['SpellCategoryID'])))
ench=T('SpellItemEnchantment'); traits=T('TraitDefinition')

# ---- procs
CLS={3:'MAGE',4:'WARRIOR',5:'WARLOCK',6:'PRIEST',7:'DRUID',8:'ROGUE',9:'HUNTER',10:'PALADIN',11:'SHAMAN'}
SELF={0,1,18,20,21,22,25,30,31,33,34,35,37,45,56,57,61,65}   # caster, party, ally
FOE={6,15,16,24,53,54,77}
PROC_AURAS={42,231}
AURA={6,35,65,119,128,143,129}   # apply aura / area auras
def buff(s):
    """'buff', 'debuff' or None for a triggered spell that puts a timed aura (1..60 s) on someone"""
    if s not in name: return None
    d=dur(s); au=[x for x in eff[s] if x['e'] in AURA]
    if not au or not (0<d<=60): return None
    return 'debuff' if all(x['t0'] in FOE for x in au) else 'buff'
def triggered(s,depth=0,seen=None):
    """timed auras a passive or proc spell can cause, with the path length"""
    seen=seen if seen is not None else set()
    if s in seen or depth>3: return set()
    seen.add(s); out=set()
    for x in eff[s]:
        if (x['a'] in PROC_AURAS or x['a'] in (23,227) or x['e'] in (64,32,151)) and x['t']:
            if buff(x['t']): out.add(x['t'])
            out|=triggered(x['t'],depth+1,seen)
    return out
P={} # buff -> dict
def add(s,src,by,cls=None):
    e=P.setdefault(s,dict(src=set(),by=collections.defaultdict(set),cls=set()))
    e['src'].add(src); e['by'][src].add(by)
    if cls: e['cls'].add(cls)
# talents
tal=set()
for r in traits:
    for k in ('SpellID','VisibleSpellID'):
        s=I(r[k])
        if s: tal.add(s)
for s in tal:
    for b in triggered(s): add(b,'talent',s,CLS.get(clsset.get(s)) or CLS.get(clsset.get(b)))
# items: chance on hit (2) = the item casts; on equip (1) = a passive that may proc
for i,v in itemfx.items():
    if i not in item or I(item[i]['ClassID']) not in (2,4): continue
    for t,s,_ in v:
        if t==2 and buff(s): add(s,'item',i)
        if t in (1,2):
            for b in triggered(s): add(b,'item',i)
# enchants: 1 = casts on hit, 3 = passive on the wearer
used=set()
for r in ench:
    for k in range(3):
        f,s=I(r['Effect_%d'%k]),I(r['EffectArg_%d'%k])
        if f==1 and buff(s): add(s,'enchant',I(r['ID']))
        if f in (1,3):
            for b in triggered(s): add(b,'enchant',I(r['ID']))

# ---- hand lists and output
old=lambda s:398000<=s<1240000            # Season of Discovery leftovers in the client
# talents whose effect the server scripts: talent -> its buff (same name, short, on the same class)
SCRIPTED={12317:12880,16487:16488,12319:12966,16256:16257,20127:20128,18094:17941,1225472:1261483,400647:400669,
 400624:400625,1323967:1323969,1323964:1323965,440870:440873,1293695:1293696,437032:1242853,18073:1293803,17804:18371,
 412732:412735,27811:27813,1326159:1326168,408258:408261,408248:408255,1329328:1310703,19184:19185,1310533:1310536,
 415405:415407,1223987:1242512,415059:415058,426065:437063,1328544:1328551,20210:20272,30160:30165,1223031:1238931,
 408498:408505,415140:415144}
MAN={12317:'WARRIOR',16487:'WARRIOR',12319:'WARRIOR',16256:'SHAMAN',20127:'PALADIN',18094:'WARLOCK',1323964:'WARRIOR'}
for t,b in SCRIPTED.items():
    assert t in tal and buff(b),(t,b)
    add(b,'talent',t,CLS.get(clsset.get(t)) or MAN.get(t) or CLS.get(clsset.get(b)))
P[15271]['cls'].add('PRIEST')
def lua_list(l): return '{ '+', '.join(map(str,l))+' }'
rows=[]
for s,e in sorted(P.items()):
    if old(s) and 'talent' not in e['src']: continue
    src='talent' if 'talent' in e['src'] else 'enchant' if 'enchant' in e['src'] else 'item'
    f=['src = "%s"'%src]
    c=sorted(e['cls'])
    if src=='talent' and len(c)==1: f.append('class = "%s"'%c[0])
    f.append('dur = %g'%dur(s))
    if buff(s)=='debuff': f.append('debuff = true')
    for k in ('talent','enchant','item'):
        if e['by'].get(k): f.append('%ss = %s'%(k,lua_list(sorted(e['by'][k]))))
    rows.append('\t[%d] = { %s }, -- %s'%(s,', '.join(f),name[s]))
H='-- ProcFlare: %s\n-- Copyright (c) 2026 Bencepo. All rights reserved.\n--\n-- GENERATED from the data tables of the WoW Forever client, build '+BUILD+'. Do not edit by hand.\n'
open(os.path.join(OUT,'ProcData.lua'),'w',encoding='utf-8',newline='\n').write(H%'which spells are procs'+'''--
-- [buff or debuff spell ID] = { src = what causes it: "talent", "enchant" or "item"; class = whose talent;
-- dur = seconds; debuff = true: on the target; talents, enchants, items = the IDs that cause it }.
-- Spells a player casts are not in here. Some talents are scripted by the game's server; their buff was
-- matched by hand (same name and class).

local _, ns = ...
ns.ProcData = {
'''+'\n'.join(rows)+'\n}\n')
# consumables
def auras(s): return [x for x in eff[s] if x['e'] in AURA]
STAT={22,29,79,99,13,83,85,34,30,137,80,143,8}
def long_trigger(s):
    for x in eff[s]:
        if x['t'] and dur(x['t'])>=300 and auras(x['t']): return x['t']
        if x['t']:
            for y in eff[x['t']]:
                if y['t'] and dur(y['t'])>=300 and auras(y['t']): return y['t']
EN={I(r['ID']):r for r in ench}
def OIL(e): # oils and stones; not rogue poisons and fishing lures (names of the enchant)
    n=(EN.get(e) or {}).get('Name_lang','').lower()
    return e in EN and not any(w in n for w in ('poison','fishing','lure'))
# consumables, and trade goods 12: Lesser Wizard Oil and Lesser Mana Oil
CONS={(0,n) for n in range(20)}|{(7,12)}
out={}
for i,v in sorted(itemfx.items()):
    if i not in item or (I(item[i]["ClassID"]),I(item[i]["SubclassID"])) not in CONS: continue
    sub=I(item[i]['SubclassID']); sub=8 if sub==12 else sub; use=[s for t,s,_ in v if t==0 and s in name]
    if not use: continue
    s=use[0]; E=eff[s]; A={x['a'] for x in auras(s)}; kind=b=None
    if sub==3 and auras(s) and dur(s)>=300: kind,b='FLASK',s
    elif sub==2 and auras(s) and dur(s)>=300: kind,b='ELIXIR',s
    elif sub==4 and A&{22,29,674} and dur(s)>=300: kind,b='SCROLL',s
    elif sub==7: kind='BANDAGE'
    elif sub in (6,8) and any(x["e"]==54 and OIL(x["m"]) for x in E): kind="WEAPON"
    elif sub==1 and any(x['e']==10 for x in E) and not any(x['e']==30 for x in E): kind='HEALPOT'
    elif sub==1 and any(x['e']==30 and x['m']==0 for x in E) and not any(x['e']==10 for x in E): kind='MANAPOT'
    elif sub==5:
        w=long_trigger(s)
        if w: kind,b='BUFFFOOD',w
        elif 84 in A or 20 in A: kind='FOOD'
        elif 85 in A or 21 in A: kind='DRINK'
    if kind and not name[s].startswith(("Soul of","Test")): out[i]=(kind,s,b)
rows=['\t[%d] = { kind = "%s", spell = %d%s },'%(i,k,s,', buff = %d'%b if b else '') for i,(k,s,b) in out.items()]
open(os.path.join(OUT,'ConsData.lua'),'w',encoding='utf-8',newline='\n').write(H%'which items are consumables'+'''--
-- [item ID] = { kind, spell = the spell its use casts, buff = the buff it leaves (food: Well Fed) }.
-- Items that are not in here are judged by class, subclass and the client's own words (ConsKind.lua).

local _, ns = ...
ns.ConsData = { items = {
'''+'\n'.join(rows)+'\n} }\n')
