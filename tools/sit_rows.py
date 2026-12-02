# Dec 2: the Modern Interiors generator's sitting row (row 4: six frames facing right, six facing left) added to
# the end of every character part sheet in art/characters/mi/ (as row 8), so people can sit on chairs. Run last by
# import_packs.py, or alone:  python3 tools/sit_rows.py <packs dir> <art dir>
import os, sys
from PIL import Image
try:
    SRC
except NameError:
    SRC, OUT = sys.argv[1], sys.argv[2]
SIT_ROW = 4
CG = os.path.join(SRC, "moderninteriors-win", "2_Characters", "Character_Generator")
AD = os.path.join(SRC, "modernexteriors-win", "Modern_Exteriors_16x16", "Character_Generator_Addons_16x16")
ADDONS = {"40_01": "Outfit_Soldier", "41_01": "Outfit_Firefighter", "42_01": "Outfit_Military_General", "43_01": "Outfit_Postman",
          "44_01": "Outfit_Scout_16x16_1", "44_02": "Outfit_Scout_16x16_2", "44_03": "Outfit_Scout_16x16_3",
          "20_Worker_Helmet_01": "Accessory_20_Worker_Helmet", "21_Worker_Jacket_01": "Accessory_21_Worker_Jacket",
          "22_Scout_Snapback_01": "Accessory_22_Scout_Snapback", "26_Postman_Hat_01": "Accessory_26_Postman_Hat_and_Bag",
          "27_Soldier_Helmet_01": "Accessory_27_Soldier_Helmet", "28_General_Hat_01": "Accessory_28_Military_General_Hat"}
n = 0
if os.path.isdir(CG):
    for part, folder, prefix in [("body", "Bodies", "Body_"), ("eyes", "Eyes", "Eyes_"), ("outfit", "Outfits", "Outfit_"),
                                 ("hair", "Hairstyles", "Hairstyle_"), ("acc", "Accessories", "Accessory_")]:
        d = os.path.join(OUT, "characters", "mi", part)
        for f in sorted(os.listdir(d)):
            if not f.endswith(".png"): continue
            key = f[:-4]
            src = os.path.join(CG, folder, "16x16", prefix + key + ".png")
            if not os.path.exists(src) and key in ADDONS:
                nm = ADDONS[key]
                src = os.path.join(AD, nm + ("" if nm.endswith(("_1", "_2", "_3")) else "_16x16") + ".png")
            if not os.path.exists(src): continue
            cur = Image.open(os.path.join(d, f)).convert("RGBA")
            if cur.size[1] >= 9 * 32: continue          # already has it
            sheet = Image.open(src).convert("RGBA")
            out = Image.new("RGBA", (cur.size[0], 9 * 32), (0, 0, 0, 0))
            out.alpha_composite(cur, (0, 0))
            if sheet.size[1] >= (SIT_ROW + 1) * 32:
                out.alpha_composite(sheet.crop((0, SIT_ROW * 32, min(cur.size[0], sheet.size[0]), SIT_ROW * 32 + 32)), (0, 8 * 32))
            out.save(os.path.join(d, f))
            n += 1
print("sitting rows added:", n)
