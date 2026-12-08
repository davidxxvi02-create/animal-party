"""Genera los recursos nativos de Godot (.tres): SpriteFrames, CharacterData (con
MoveData) y StageData, a partir de los fotogramas extraídos y de las tablas de
diseño de este archivo (frame data, knockback, hitboxes...).
Uso: python3 gen_resources.py <raiz_proyecto>"""
import sys, os, json
from PIL import Image

ROOT = sys.argv[1] if len(sys.argv) > 1 else "."
TARGET_HEIGHT = 112.0   # altura en pantalla (px de mundo) del personaje de pie

# ---------------------------------------------------------------- personajes
# Animaciones derivadas: qué fotogramas de la hoja se usan para cada estado.
ANIMS = {
    # nombre: (lista de (fila, idx) | "row:<fila>", fps, loop)
    "idle":        ([("basic", 0)], 1.0, True),
    "run":         ([("jump", 0), ("jump", 5)], 8.0, True),
    "jump":        ([("jump", 0), ("jump", 1)], 10.0, False),
    "double_jump": ([("jump", 2), ("jump", 3), ("jump", 4)], 14.0, False),
    "fall":        ([("jump", 3)], 1.0, True),
    "hurt":        ([("dodge", 0)], 1.0, True),
    "basic":       ("row:basic", 12.0, False),
    "strong":      ("row:strong", 12.0, False),
    "dodge":       ("row:dodge", 22.0, False),
}
OVERRIDES = {  # ajustes por personaje (pose de carrera / caída / daño)
    "rayo":  {"fall": [("jump", 1)], "hurt": [("dodge", 3)]},
    "drake": {"run": [("jump", 2), ("jump", 5)], "fall": [("jump", 4)], "hurt": [("dodge", 1)]},
    "lyra":  {"run": [("jump", 0), ("jump", 2)], "fall": [("jump", 5)]},
}

FX = "res://assets/fx/"
CHARS = {
 "kael": dict(name="Kael", title="El Caballero", color=(0.35, 0.58, 1.0),
   desc="Caballero de armadura plateada. Espadazos de gran alcance y mucho poder.",
   run=400, air=370, jump=1050, djump=950, weight=1.12, stats=(4, 2, 4),
   basic=dict(startup=6, active=4, recovery=12, aframe=4, dmg=7, bkb=250, kbg=3.1, ang=38,
              hb=(62, -58), hs=(110, 84), swing="swing_light", hit="sword_clang", fx="slash_blue_small", fxs=0.9, shake=4),
   strong=dict(startup=14, active=5, recovery=20, aframe=3, dmg=16, bkb=470, kbg=8.6, ang=36,
               hb=(92, -56), hs=(170, 104), lunge=(260, 0), swing="swing_heavy", hit="hit_heavy", fx="slash_blue", fxs=1.2, shake=10)),
 "rayo": dict(name="Rayo", title="El Ninja", color=(1.0, 0.25, 0.28),
   desc="Ninja veloz. Golpes rápidos encadenados y un tajo giratorio letal.",
   run=490, air=430, jump=1100, djump=1000, weight=0.9, stats=(3, 5, 2),
   basic=dict(startup=4, active=3, recovery=9, aframe=4, dmg=5, bkb=230, kbg=2.7, ang=42,
              hb=(52, -56), hs=(88, 70), lunge=(120, 0), swing="swing_light", hit="hit_light", fx="slash_red", fxs=0.7, shake=3),
   strong=dict(startup=10, active=6, recovery=17, aframe=3, dmg=13, bkb=430, kbg=7.9, ang=48,
               hb=(46, -58), hs=(170, 110), lunge=(380, 0), swing="swing_heavy", hit="hit_heavy", fx="slash_red", fxs=1.2, shake=9)),
 "drake": dict(name="Drake", title="El Pistolero", color=(1.0, 0.7, 0.25),
   desc="Pistolero del desierto. Dispara a distancia y remata con un escopetazo.",
   run=410, air=380, jump=1040, djump=950, weight=1.0, stats=(4, 3, 5),
   basic=dict(startup=7, active=2, recovery=14, aframe=4, dmg=5, bkb=190, kbg=2.2, ang=22,
              hb=(70, -60), hs=(60, 40), proj=dict(tex="flash_small", speed=1150, life=0.42, scale=0.9),
              swing="gunshot", hit="hit_light", fx="explosion", fxs=0.45, shake=3),
   strong=dict(startup=15, active=5, recovery=22, aframe=4, dmg=15, bkb=460, kbg=8.3, ang=30,
               hb=(112, -58), hs=(180, 86), lunge=(-160, 0), swing="gunshot", hit="hit_heavy", fx="explosion", fxs=1.0, shake=11)),
 "lyra": dict(name="Lyra", title="La Hechicera", color=(0.72, 0.38, 1.0),
   desc="Hechicera del vacío. Orbes mágicos a distancia y anillos de energía.",
   run=380, air=380, jump=1030, djump=970, weight=0.95, stats=(4, 3, 4),
   basic=dict(startup=9, active=2, recovery=12, aframe=5, dmg=6, bkb=210, kbg=2.5, ang=30,
              hb=(70, -60), hs=(60, 60), proj=dict(tex="orb_purple", speed=720, life=0.75, scale=0.65),
              swing="magic_cast", hit="magic_hit", fx="spark", fxs=0.9, shake=3),
   strong=dict(startup=15, active=6, recovery=20, aframe=3, dmg=14, bkb=450, kbg=8.0, ang=50,
               hb=(40, -62), hs=(190, 150), swing="magic_cast", hit="magic_hit", fx="ring_purple", fxs=1.1, shake=10)),
}

STAGES = {
 "templo_celestial": dict(name="Templo Celestial", main=(0.10, 0.90, 0.645, 0.80),
    soft=[(0.135, 0.37, 0.355), (0.63, 0.87, 0.355), (0.39, 0.61, 0.47)], particles=(1, 1, 0.85, 0.7)),
 "santuario_nocturno": dict(name="Santuario Nocturno", main=(0.10, 0.90, 0.655, 0.80),
    soft=[(0.10, 0.37, 0.40), (0.63, 0.90, 0.40), (0.40, 0.60, 0.53)], particles=(1, 0.7, 0.9, 0.8)),
 "ciudad_neon": dict(name="Ciudad Neón", main=(0.09, 0.91, 0.60, 0.75),
    soft=[(0.15, 0.39, 0.435), (0.61, 0.87, 0.435), (0.42, 0.58, 0.505)], particles=(0.4, 0.9, 1, 0.7)),
 "bosque_encantado": dict(name="Bosque Encantado", main=(0.155, 0.835, 0.655, 0.85),
    soft=[(0.195, 0.395, 0.435), (0.605, 0.805, 0.435)], particles=(0.5, 1, 0.8, 0.8)),
}

def col(c): return "Color(%g, %g, %g, %g)" % (tuple(c) + ((1.0,) if len(c) == 3 else ()))
def v2(v): return "Vector2(%g, %g)" % tuple(v)
def q(s): return '"' + s.replace('"', '\\"') + '"'

class Tres:
    def __init__(self, typ, script_class=None):
        self.typ, self.script_class = typ, script_class
        self.ext, self.subs = [], []
    def ext_res(self, typ, path):
        for i, (t, p) in enumerate(self.ext):
            if p == path: return f'ExtResource("{i + 1}")'
        self.ext.append((typ, path)); return f'ExtResource("{len(self.ext)}")'
    def sub(self, typ, sid, props):
        self.subs.append((typ, sid, props)); return f'SubResource("{sid}")'
    def write(self, path, props):
        head = f'[gd_resource type="{self.typ}"'
        if self.script_class: head += f' script_class="{self.script_class}"'
        head += f' load_steps={len(self.ext) + len(self.subs) + 1} format=3]\n\n'
        out = [head]
        for i, (t, p) in enumerate(self.ext):
            out.append(f'[ext_resource type="{t}" path="{p}" id="{i + 1}"]\n')
        out.append("\n")
        for t, sid, pr in self.subs:
            out.append(f'[sub_resource type="{t}" id="{sid}"]\n')
            out += [f"{k} = {v}\n" for k, v in pr]
            out.append("\n")
        out.append("[resource]\n")
        out += [f"{k} = {v}\n" for k, v in props]
        os.makedirs(os.path.dirname(path), exist_ok=True)
        open(path, "w").write("".join(out))

def standing_height(png):
    im = Image.open(png).getchannel("A"); bb = im.point(lambda a: 255 if a > 150 else 0).getbbox()
    return bb[3] - bb[1]

def gen_frames(cid, meta):
    t = Tres("SpriteFrames")
    anims = []
    for an, (spec, fps, loop) in ANIMS.items():
        spec = OVERRIDES.get(cid, {}).get(an, spec)
        if isinstance(spec, str):
            row = spec.split(":")[1]
            frames = [(row, i) for i in range(meta["anims"][row])]
        else:
            frames = spec
        fr = ",\n".join('{\n"duration": 1.0,\n"texture": %s\n}' % t.ext_res(
            "Texture2D", f"res://assets/characters/{cid}/{r}_{i}.png") for r, i in frames)
        anims.append('{\n"frames": [%s],\n"loop": %s,\n"name": &"%s",\n"speed": %g\n}' % (fr, "true" if loop else "false", an, fps))
    t.write(f"{ROOT}/data/characters/{cid}_frames.tres", [("animations", "[" + ", ".join(anims) + "]")])

def move_props(t, cid, kind, m):
    p = [("script", t.ext_res("Script", "res://scripts/data/move_data.gd")),
         ("anim", f'&"{kind}"'), ("startup", m["startup"]), ("active", m["active"]),
         ("recovery", m["recovery"]), ("active_anim_frame", m["aframe"]),
         ("damage", float(m["dmg"])), ("base_knockback", float(m["bkb"])),
         ("knockback_growth", float(m["kbg"])), ("angle_deg", float(m["ang"])),
         ("hitlag_frames", 3 if kind == "basic" else 6),
         ("hitbox_offset", v2(m["hb"])), ("hitbox_size", v2(m["hs"])),
         ("lunge", v2(m.get("lunge", (0, 0)))),
         ("swing_sfx", f'&"{m["swing"]}"'), ("hit_sfx", f'&"{m["hit"]}"'),
         ("hit_fx", t.ext_res("Texture2D", FX + m["fx"] + ".png")), ("hit_fx_scale", m["fxs"]),
         ("shake", float(m["shake"]))]
    if "proj" in m:
        pr = m["proj"]
        p += [("projectile", "true"), ("projectile_texture", t.ext_res("Texture2D", FX + pr["tex"] + ".png")),
              ("projectile_speed", float(pr["speed"])), ("projectile_lifetime", pr["life"]),
              ("projectile_scale", pr["scale"])]
    return p

def gen_character(cid, c, meta):
    t = Tres("Resource", "CharacterData")
    script = t.ext_res("Script", "res://scripts/data/character_data.gd")
    frames = t.ext_res("SpriteFrames", f"res://data/characters/{cid}_frames.tres")
    h = standing_height(f"{ROOT}/assets/characters/{cid}/basic_0.png")
    scale = round(TARGET_HEIGHT / h, 3)
    basic = t.sub("Resource", "move_basic", move_props(t, cid, "basic", c["basic"]))
    strong = t.sub("Resource", "move_strong", move_props(t, cid, "strong", c["strong"]))
    props = [("script", script), ("id", f'&"{cid}"'), ("display_name", q(c["name"])),
             ("title", q(c["title"])), ("color", col(c["color"])), ("description", q(c["desc"])),
             ("frames", frames), ("sprite_anchor", v2(meta["anchor"])), ("sprite_scale", scale),
             ("portrait_full", t.ext_res("Texture2D", f"res://assets/characters/{cid}/portrait_full.png")),
             ("portrait_bust", t.ext_res("Texture2D", f"res://assets/characters/{cid}/portrait_bust.png")),
             ("head", t.ext_res("Texture2D", f"res://assets/characters/{cid}/head.png")),
             ("run_speed", float(c["run"])), ("air_speed", float(c["air"])),
             ("jump_velocity", float(c["jump"])), ("double_jump_velocity", float(c["djump"])),
             ("weight", c["weight"]), ("basic", basic), ("strong", strong),
             ("stat_power", c["stats"][0]), ("stat_speed", c["stats"][1]), ("stat_range", c["stats"][2])]
    t.write(f"{ROOT}/data/characters/{cid}.tres", props)

def gen_stage(sid, s):
    t = Tres("Resource", "StageData")
    img = Image.open(f"{ROOT}/assets/stages/{sid}.png")
    mx0, mx1, my, mb = s["main"]
    soft = ", ".join("%g, %g, %g" % p for p in s["soft"])
    spawns = "%g, %g, %g, %g" % (mx0 + (mx1 - mx0) * 0.3, my - 0.12, mx0 + (mx1 - mx0) * 0.7, my - 0.12)
    props = [("script", t.ext_res("Script", "res://scripts/data/stage_data.gd")),
             ("id", f'&"{sid}"'), ("display_name", q(s["name"])),
             ("background", t.ext_res("Texture2D", f"res://assets/stages/{sid}.png")),
             ("thumbnail", t.ext_res("Texture2D", f"res://assets/stages/{sid}_thumb.png")),
             ("world_width", float(img.width)),
             ("main_platform", "Vector4(%g, %g, %g, %g)" % s["main"]),
             ("soft_platforms", f"PackedVector3Array({soft})"),
             ("spawn_points", f"PackedVector2Array({spawns})"),
             ("music", t.ext_res("AudioStream", "res://assets/music/battle.ogg")),
             ("particles_color", col(s["particles"]))]
    t.write(f"{ROOT}/data/stages/{sid}.tres", props)

if __name__ == "__main__":
    meta = json.load(open(f"{ROOT}/assets/characters/frames_meta.json"))
    for cid, c in CHARS.items():
        gen_frames(cid, meta[cid]); gen_character(cid, c, meta[cid])
    for sid, s in STAGES.items():
        gen_stage(sid, s)
    print("ok")
