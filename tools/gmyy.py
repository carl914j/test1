"""Helpers for writing GameMaker 2024 project files (.yy / .yyp) for the test1 project.

Use these instead of hand-writing JSON, so new assets match the IDE's format exactly.

    import sys; sys.path.insert(0, 'tools')     # run from the project folder
    from gmyy import *
    P = '.'                                      # the project folder (the one with test1.yyp)
    new_object(P, 'o_npc25', ['Create_0', 'Step_0', 'Draw_0'],
               props=[('kind', 'string', 'sleeper'), ('route', 'string', '')], parent=None, sprite='spr_block')
    add_event(P, 'o_player', 'Step_2')            # registers the event in the .yy (write the .gml yourself)
    new_script(P, 'scr_stealth')                  # creates the .yy and an empty .gml if missing
    new_sound(P, 'snd_step', 'path/to/snd_step.wav')   # copies the .wav into sounds/snd_step/ and registers it
    Room(P, 'h25_cottage', 1600, 1152)            # see the Room class below
    check_project(P)                              # every .yy referenced by test1.yyp exists, events have .gml files...

Event file names: Create_0, Destroy_0, Step_0 (Step), Step_1 (Begin Step), Step_2 (End Step),
Alarm_0..11, Draw_0 (Draw), Draw_72 (Draw Begin), Draw_73 (Draw End), Draw_64 (Draw GUI),
Draw_74 (Draw GUI Begin), Draw_75 (Draw GUI End), CleanUp_0, Other_4 (Room Start), Other_5 (Room End).
Variable Definition types: 'real', 'int', 'string', 'bool' (value 'True'/'False'), 'expr'.
"""
import os, re, json

EVENTS = {
    'Create_0': (0, 0), 'Destroy_0': (1, 0), 'Step_0': (3, 0), 'Step_1': (3, 1), 'Step_2': (3, 2),
    'Draw_0': (8, 0), 'Draw_64': (8, 64), 'Draw_72': (8, 72), 'Draw_73': (8, 73), 'Draw_74': (8, 74),
    'Draw_75': (8, 75), 'CleanUp_0': (12, 0), 'Other_4': (7, 4), 'Other_5': (7, 5),
}
for _i in range(12):
    EVENTS[f'Alarm_{_i}'] = (2, _i)
VARTYPE = {'real': 0, 'int': 1, 'string': 2, 'bool': 3, 'expr': 4}


def _loadyy(path):
    t = open(path).read()
    return json.loads(re.sub(r',(\s*[}\]])', r'\1', t))


def _event_line(e):
    t, n = EVENTS[e]
    return ('    {"$GMEvent":"v1","%%Name":"%s","collisionObjectId":null,"eventNum":%d,"eventType":%d,'
            '"isDnD":false,"name":"%s","resourceType":"GMEvent","resourceVersion":"2.0",},\n') % (e, n, t, e)


def _prop_line(name, vt, val):
    return ('    {"$GMObjectProperty":"v2","%%Name":"%s","filters":[],"listItems":[],"multiselect":false,'
            '"name":"%s","rangeEnabled":false,"rangeMax":10.0,"rangeMin":0.0,"resourceType":"GMObjectProperty",'
            '"resourceVersion":"2.0","value":"%s","varType":%d,},\n') % (name, name, val, VARTYPE[vt])


def add_resource(P, name, folder):
    """Registers an asset in test1.yyp (folder: objects, scripts, rooms, sprites, sounds)."""
    yyp = f'{P}/test1.yyp'
    s = open(yyp).read()
    line = '    {"id":{"name":"%s","path":"%s/%s/%s.yy",},},\n' % (name, folder, name, name)
    if f'"name":"{name}","path"' in s:
        return
    anchor = '  "resources":[\n'
    assert anchor in s
    s = s.replace(anchor, anchor + line, 1)
    open(yyp, 'w').write(s)


def add_room_order(P, room, after=None):
    yyp = f'{P}/test1.yyp'
    s = open(yyp).read()
    line = '    {"roomId":{"name":"%s","path":"rooms/%s/%s.yy",},},\n' % (room, room, room)
    if line in s:
        return
    a = s.index('  "RoomOrderNodes":[\n')
    b = s.index('  ],', a)
    if after:
        prev = '    {"roomId":{"name":"%s","path":"rooms/%s/%s.yy",},},\n' % (after, after, after)
        i = s.index(prev, a) + len(prev)
        s = s[:i] + line + s[i:]
    else:
        s = s[:b] + line + s[b:]
    open(yyp, 'w').write(s)


def new_object(P, name, events, props=(), parent=None, sprite='spr_block', visible=True, persistent=False):
    """Creates objects/<name>/<name>.yy (events listed; write their .gml files yourself) and registers it.
    props: list of (name, type, default value as string). Overwrites an existing .yy."""
    d = f'{P}/objects/{name}'
    os.makedirs(d, exist_ok=True)
    par = 'null' if not parent else '{\n    "name":"%s",\n    "path":"objects/%s/%s.yy",\n  }' % (parent, parent, parent)
    spr = 'null' if not sprite else '{\n    "name":"%s",\n    "path":"sprites/%s/%s.yy",\n  }' % (sprite, sprite, sprite)
    ps = ''.join(_prop_line(*p) for p in props)
    s = ('{\n  "$GMObject":"",\n  "%%Name":"%s",\n  "eventList":[\n%s  ],\n  "managed":true,\n  "name":"%s",\n'
         '  "overriddenProperties":[],\n  "parent":{\n    "name":"Objects",\n    "path":"folders/Objects.yy",\n  },\n'
         '  "parentObjectId":%s,\n  "persistent":%s,\n  "physicsAngularDamping":0.1,\n  "physicsDensity":0.5,\n'
         '  "physicsFriction":0.2,\n  "physicsGroup":0,\n  "physicsKinematic":false,\n  "physicsLinearDamping":0.1,\n'
         '  "physicsObject":false,\n  "physicsRestitution":0.1,\n  "physicsSensor":false,\n  "physicsShape":1,\n'
         '  "physicsShapePoints":[],\n  "physicsStartAwake":true,\n  "properties":[\n%s  ],\n'
         '  "resourceType":"GMObject",\n  "resourceVersion":"2.0",\n  "solid":false,\n  "spriteId":%s,\n'
         '  "spriteMaskId":null,\n  "visible":%s,\n}') % (
        name, ''.join(_event_line(e) for e in events), name, par, 'true' if persistent else 'false', ps, spr,
        'true' if visible else 'false')
    if not props:
        s = s.replace('"properties":[\n  ],', '"properties":[],')
    open(f'{d}/{name}.yy', 'w').write(s)
    add_resource(P, name, 'objects')


def add_event(P, obj, event):
    """Adds an event to an existing object's .yy (does nothing if it is already there)."""
    p = f'{P}/objects/{obj}/{obj}.yy'
    s = open(p).read()
    if f'"%Name":"{event}"' in s:
        return
    anchor = '  "eventList":[\n'
    if '"eventList":[],' in s:
        s = s.replace('"eventList":[],', '"eventList":[\n' + _event_line(event) + '  ],')
    else:
        s = s.replace(anchor, anchor + _event_line(event), 1)
    open(p, 'w').write(s)


def add_object_props(P, obj, props):
    """Adds Variable Definitions to an existing object (skips names that exist)."""
    p = f'{P}/objects/{obj}/{obj}.yy'
    s = open(p).read()
    new = ''.join(_prop_line(*q) for q in props if f'"%Name":"{q[0]}","filters"' not in s)
    if not new:
        return
    if '"properties":[],' in s:
        s = s.replace('"properties":[],', '"properties":[\n' + new + '  ],', 1)
    else:
        s = s.replace('  "properties":[\n', '  "properties":[\n' + new, 1)
    open(p, 'w').write(s)


def new_script(P, name):
    d = f'{P}/scripts/{name}'
    os.makedirs(d, exist_ok=True)
    open(f'{d}/{name}.yy', 'w').write(
        '{\n  "$GMScript":"v1",\n  "%%Name":"%s",\n  "isCompatibility":false,\n  "isDnD":false,\n  "name":"%s",\n'
        '  "parent":{\n    "name":"Scripts",\n    "path":"folders/Scripts.yy",\n  },\n'
        '  "resourceType":"GMScript",\n  "resourceVersion":"2.0",\n}' % (name, name))
    if not os.path.exists(f'{d}/{name}.gml'):
        open(f'{d}/{name}.gml', 'w').write('')
    add_resource(P, name, 'scripts')


def add_folder(P, name, path):
    """Adds an asset browser folder to test1.yyp (e.g. 'Sounds', 'folders/Sounds.yy') if it is missing."""
    yyp = f'{P}/test1.yyp'
    s = open(yyp).read()
    if f'"folderPath":"{path}"' in s:
        return
    line = ('    {"$GMFolder":"","%%Name":"%s","folderPath":"%s","name":"%s","resourceType":"GMFolder",'
            '"resourceVersion":"2.0",},\n') % (name, path, name)
    a = s.index('  "Folders":[\n')
    b = s.index('  ],', a)
    s = s[:b] + line + s[b:]
    open(yyp, 'w').write(s)


def _wav_info(path):
    """(sample rate, channels, bits per sample, seconds) of a .wav file."""
    import wave
    with wave.open(path, 'rb') as w:
        return w.getframerate(), w.getnchannels(), w.getsampwidth() * 8, w.getnframes() / float(w.getframerate())


def new_sound(P, name, wav, compression=0, volume=1.0, preload=False):
    """Creates sounds/<name>/<name>.yy + <name>.wav (copied from `wav`) and registers it in test1.yyp,
    in the 'Sounds' folder. Format: a GameMaker 2024.14 GMSound "v2" resource.
    compression: 0 uncompressed (short effects), 1 compressed (Ogg, decompressed while playing),
    2 uncompressed on load, 3 compressed + streamed (long music). Overwrites an existing sound."""
    import shutil
    d = f'{P}/sounds/{name}'
    os.makedirs(d, exist_ok=True)
    dst = f'{d}/{name}.wav'
    if os.path.abspath(wav) != os.path.abspath(dst):
        shutil.copyfile(wav, dst)
    rate, chans, bits, secs = _wav_info(dst)
    s = ('{\n  "$GMSound":"v2",\n  "%%Name":"%s",\n  "audioGroupId":{\n    "name":"audiogroup_default",\n'
         '    "path":"audiogroups/audiogroup_default",\n  },\n  "bitDepth":%d,\n  "channelFormat":%d,\n'
         '  "compression":%d,\n  "compressionQuality":4,\n  "conversionMode":0,\n  "duration":%s,\n'
         '  "exportDir":"",\n  "name":"%s",\n  "parent":{\n    "name":"Sounds",\n    "path":"folders/Sounds.yy",\n'
         '  },\n  "preload":%s,\n  "resourceType":"GMSound",\n  "resourceVersion":"2.0",\n  "sampleRate":%d,\n'
         '  "soundFile":"%s.wav",\n  "volume":%s,\n}') % (
        name, 1 if bits == 16 else 0, 0 if chans == 1 else 1, compression, repr(round(secs, 6)), name,
        'true' if preload else 'false', rate, name, repr(float(volume)))
    open(f'{d}/{name}.yy', 'w').write(s)
    add_folder(P, 'Sounds', 'folders/Sounds.yy')
    add_resource(P, name, 'sounds')


def _check_sound(P, path, y):
    """Problems with one GMSound .yy (see new_sound)."""
    probs = []
    d = os.path.dirname(path)
    need = ('audioGroupId', 'bitDepth', 'channelFormat', 'compression', 'duration', 'name', 'parent',
            'preload', 'resourceType', 'resourceVersion', 'sampleRate', 'soundFile', 'volume')
    for k in need:
        if k not in y:
            probs.append(f"sound {y.get('name')}: missing field {k}")
    if y.get('resourceType') != 'GMSound':
        probs.append(f"sound {y.get('name')}: resourceType should be GMSound")
    if os.path.basename(d) != y.get('name'):
        probs.append(f"sound {y.get('name')}: folder name does not match")
    f = f"{d}/{y.get('soundFile', '')}"
    if not y.get('soundFile') or not os.path.exists(f):
        probs.append(f"sound {y.get('name')}: sound file {f} is missing")
        return probs
    if f.endswith('.wav'):
        try:
            rate, chans, bits, secs = _wav_info(f)
        except Exception as e:
            return probs + [f"sound {y.get('name')}: unreadable wav: {e}"]
        if rate != y.get('sampleRate'):
            probs.append(f"sound {y.get('name')}: sampleRate {y.get('sampleRate')} but the wav is {rate} Hz")
        if (bits == 16) != (y.get('bitDepth') == 1):
            probs.append(f"sound {y.get('name')}: bitDepth does not match the wav ({bits} bit)")
        if (chans == 1) != (y.get('channelFormat') == 0):
            probs.append(f"sound {y.get('name')}: channelFormat does not match the wav ({chans} channels)")
        if abs(secs - float(y.get('duration', 0))) > 0.01:
            probs.append(f"sound {y.get('name')}: duration {y.get('duration')} but the wav lasts {secs:.3f} s")
    ag = y.get('audioGroupId') or {}
    if ag.get('name') != 'audiogroup_default':
        probs.append(f"sound {y.get('name')}: audio group {ag.get('name')} (only audiogroup_default exists)")
    return probs


def _owner_of_prop(P, obj, prop):
    """The object that DEFINES a Variable Definition (walks up the parents)."""
    seen = 0
    while obj and seen < 20:
        y = _loadyy(f'{P}/objects/{obj}/{obj}.yy')
        if any(q['name'] == prop for q in y.get('properties', [])):
            return obj
        obj = y['parentObjectId']['name'] if y.get('parentObjectId') else None
        seen += 1
    raise ValueError(f'{prop} is not a Variable Definition of {obj} or its parents')


class Room:
    """Builds a room .yy. Coordinates are room pixels. spr_block is 32x32 with origin 0,0, so an
    instance's rectangle is (x, y) .. (x + 32*scaleX, y + 32*scaleY).

        r = Room(P, 'h25_cottage', 1600, 1152)
        r.add('o_world25', 16, 16)
        r.rect('o_floor25', 0, 0, 1600, 1152, style='snow')       # rectangle helper (x1, y1, x2, y2)
        r.rect('o_wall25', 192, 256, 896, 272, style='olive', windows=2)
        r.stand('o_prop25', 420, 300, kind='fireplace')            # anchor: centre x, floor line y
        r.add('o_item', 440, 560, 0.625, 0.625, item_name='Laptop', item_value=900)
        r.save(order_after='test25')                               # writes the .yy, registers it, room order
    """

    def __init__(self, P, name, w, h, view=(960, 540), port=(1920, 1080)):
        self.P, self.name, self.w, self.h, self.view, self.port = P, name, w, h, view, port
        self.insts = []

    def add(self, obj, x, y, sx=1.0, sy=1.0, **props):
        n = len(self.insts) + 1
        iname = 'inst_%s_%03d' % (re.sub(r'[^A-Za-z0-9]', '', self.name)[:10].upper(), n)
        ps = ''
        for k, v in props.items():
            if isinstance(v, bool):
                v = 'True' if v else 'False'
            owner = _owner_of_prop(self.P, obj, k)
            ps += ('\n            {"$GMOverriddenProperty":"v1","%%Name":"","name":"","objectId":{"name":"%s","path":"objects/%s/%s.yy",},'
                   '"propertyId":{"name":"%s","path":"objects/%s/%s.yy",},"resourceType":"GMOverriddenProperty",'
                   '"resourceVersion":"2.0","value":"%s",},') % (obj, obj, obj, k, owner, owner, str(v).replace('"', '\\"'))
        if ps:
            ps += '\n          '
        self.insts.append((iname, ('        {"$GMRInstance":"v4","%%Name":"%s","colour":4294967295,"frozen":false,'
                           '"hasCreationCode":false,"ignore":false,"imageIndex":0,"imageSpeed":1.0,"inheritCode":false,'
                           '"inheritedItemId":null,"inheritItemSettings":false,"isDnd":false,"name":"%s","objectId":'
                           '{"name":"%s","path":"objects/%s/%s.yy",},"properties":[%s],"resourceType":"GMRInstance",'
                           '"resourceVersion":"2.0","rotation":0.0,"scaleX":%r,"scaleY":%r,"x":%r,"y":%r,},\n') % (
            iname, iname, obj, obj, obj, ps, float(sx), float(sy), float(x), float(y))))
        return iname

    def rect(self, obj, x1, y1, x2, y2, **props):
        return self.add(obj, x1, y1, (x2 - x1) / 32, (y2 - y1) / 32, **props)

    def stand(self, obj, ax, ay, **props):
        """Places a 32x32 block whose bottom-centre is (ax, ay): how o_prop25 / o_decor25 are anchored."""
        return self.add(obj, ax - 16, ay - 32, 1, 1, **props)

    def save(self, order_after=None):
        P, N = self.P, self.name
        order = ''.join('    {"name":"%s","path":"rooms/%s/%s.yy",},\n' % (nm, N, N) for nm, _ in self.insts)
        body = ''.join(s for _, s in self.insts)
        v0 = ('    {"hborder":32,"hport":%d,"hspeed":-1,"hview":%d,"inherit":false,"objectId":null,"vborder":32,'
              '"visible":true,"vspeed":-1,"wport":%d,"wview":%d,"xport":0,"xview":0,"yport":0,"yview":0,},\n') % (
            self.port[1], self.view[1], self.port[0], self.view[0])
        vx = ('    {"hborder":32,"hport":768,"hspeed":-1,"hview":768,"inherit":false,"objectId":null,"vborder":32,'
              '"visible":false,"vspeed":-1,"wport":1366,"wview":1366,"xport":0,"xview":0,"yport":0,"yview":0,},\n') * 7
        room = ('{\n  "$GMRoom":"v1",\n  "%%Name":"%s",\n  "creationCodeFile":"",\n  "inheritCode":false,\n'
                '  "inheritCreationOrder":false,\n  "inheritLayers":false,\n  "instanceCreationOrder":[\n%s  ],\n'
                '  "isDnd":false,\n  "layers":[\n    {"$GMRInstanceLayer":"","%%Name":"Instances","depth":0,'
                '"effectEnabled":true,"effectType":null,"gridX":16,"gridY":16,"hierarchyFrozen":false,'
                '"inheritLayerDepth":false,"inheritLayerSettings":false,"inheritSubLayers":true,"inheritVisibility":true,'
                '"instances":[\n%s      ],"layers":[],"name":"Instances","properties":[],"resourceType":"GMRInstanceLayer",'
                '"resourceVersion":"2.0","userdefinedDepth":false,"visible":true,},\n    {"$GMRBackgroundLayer":"",'
                '"%%Name":"Background","animationFPS":15.0,"animationSpeedType":0,"colour":4280819226,"depth":100,'
                '"effectEnabled":true,"effectType":null,"gridX":32,"gridY":32,"hierarchyFrozen":false,"hspeed":0.0,'
                '"htiled":false,"inheritLayerDepth":false,"inheritLayerSettings":false,"inheritSubLayers":true,'
                '"inheritVisibility":true,"layers":[],"name":"Background","properties":[],"resourceType":"GMRBackgroundLayer",'
                '"resourceVersion":"2.0","spriteId":null,"stretch":false,"userdefinedAnimFPS":false,"userdefinedDepth":false,'
                '"visible":true,"vspeed":0.0,"vtiled":false,"x":0,"y":0,},\n  ],\n  "name":"%s",\n  "parent":{\n'
                '    "name":"test1",\n    "path":"test1.yyp",\n  },\n  "parentRoom":null,\n  "physicsSettings":{\n'
                '    "inheritPhysicsSettings":false,\n    "PhysicsWorld":false,\n    "PhysicsWorldGravityX":0.0,\n'
                '    "PhysicsWorldGravityY":10.0,\n    "PhysicsWorldPixToMetres":0.1,\n  },\n  "resourceType":"GMRoom",\n'
                '  "resourceVersion":"2.0",\n  "roomSettings":{\n    "Height":%d,\n    "inheritRoomSettings":false,\n'
                '    "persistent":false,\n    "Width":%d,\n  },\n  "sequenceId":null,\n  "views":[\n%s  ],\n'
                '  "viewSettings":{\n    "clearDisplayBuffer":true,\n    "clearViewBackground":false,\n'
                '    "enableViews":true,\n    "inheritViewSettings":false,\n  },\n  "volume":1.0,\n}') % (
            N, order, body, N, self.h, self.w, v0 + vx)
        os.makedirs(f'{P}/rooms/{N}', exist_ok=True)
        open(f'{P}/rooms/{N}/{N}.yy', 'w').write(room)
        add_resource(P, N, 'rooms')
        add_room_order(P, N, order_after)


def check_project(P):
    """Static checks of the project files. Returns a list of problems (empty = fine)."""
    probs = []
    yyp = _loadyy(f'{P}/test1.yyp')
    names = set()
    for r in yyp['resources']:
        path = f"{P}/{r['id']['path']}"
        names.add(r['id']['name'])
        if not os.path.exists(path):
            probs.append(f'missing {path}')
            continue
        try:
            y = _loadyy(path)
        except Exception as e:
            probs.append(f'bad json {path}: {e}')
            continue
        if path.startswith(f'{P}/objects/'):
            d = os.path.dirname(path)
            byn = {v: k for k, v in EVENTS.items()}
            for ev in y.get('eventList', []):
                if not ev['name']:   # older files leave the name empty; the IDE derives it
                    ev['name'] = byn.get((ev['eventType'], ev['eventNum']), f"?{ev['eventType']}_{ev['eventNum']}")
                if not os.path.exists(f"{d}/{ev['name']}.gml"):
                    probs.append(f"{y['name']}: event {ev['name']} has no .gml file")
                if ev['name'] in EVENTS and EVENTS[ev['name']] != (ev['eventType'], ev['eventNum']):
                    probs.append(f"{y['name']}: event {ev['name']} has wrong type/num")
            for f in os.listdir(d):
                if f.endswith('.gml') and not any(ev['name'] == f[:-4] for ev in y.get('eventList', [])):
                    probs.append(f"{y['name']}: {f} is not registered in the .yy (the IDE ignores it)")
            for k in ('parentObjectId', 'spriteId'):
                if y.get(k) and y[k]['name'] not in names and not os.path.exists(f"{P}/{y[k]['path']}"):
                    probs.append(f"{y['name']}: {k} {y[k]['name']} does not exist")
        if path.startswith(f'{P}/sounds/'):
            probs += _check_sound(P, path, y)
            par = (y.get('parent') or {}).get('path', '')
            if par.startswith('folders/') and not any(f['folderPath'] == par for f in yyp.get('Folders', [])):
                probs.append(f"sound {y.get('name')}: parent folder {par} is not in test1.yyp's Folders")
        if path.startswith(f'{P}/rooms/'):
            for L in y['layers']:
                for i in L.get('instances', []):
                    o = i['objectId']['name']
                    if not os.path.exists(f'{P}/objects/{o}/{o}.yy'):
                        probs.append(f"room {y['name']}: instance of missing object {o}")
                        continue
                    for pr in i.get('properties', []):
                        try:
                            owner = _owner_of_prop(P, o, pr['propertyId']['name'])
                            if owner != pr['propertyId']['path'].split('/')[1]:
                                probs.append(f"room {y['name']}: {o}.{pr['propertyId']['name']} propertyId path should name {owner}")
                        except ValueError as e:
                            probs.append(f"room {y['name']}: {e}")
            ids = [i['name'] for L in y['layers'] for i in L.get('instances', [])]
            order = [i['name'] for i in y['instanceCreationOrder']]
            if sorted(ids) != sorted(order):
                probs.append(f"room {y['name']}: instanceCreationOrder does not match the instances")
    for rn in yyp['RoomOrderNodes']:
        if rn['roomId']['name'] not in names:
            probs.append(f"room order lists {rn['roomId']['name']} which is not a resource")
    for d in ('objects', 'scripts', 'rooms', 'sounds'):
        if not os.path.isdir(f'{P}/{d}'):
            continue
        for n in os.listdir(f'{P}/{d}'):
            if n not in names and os.path.isdir(f'{P}/{d}/{n}'):
                probs.append(f'{d}/{n} exists on disk but is not in test1.yyp')
    return probs


if __name__ == '__main__':
    import sys
    pr = check_project(sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    print('\n'.join(pr) if pr else 'project files OK')
