"""Who the people of Nacre are, in MakeHuman terms (0..1 macros).

`tall` is in metres, without the hair. `dye` is the hair,
`tone` multiplies the skin picture.
"""
C, A, F = "caucasian", "asian", "african"
WORK, STRIPE, JACKET, TEE, OVERALL = ["male_" + n for n in ("casualsuit01", "casualsuit03", "casualsuit05", "casualsuit06", "worksuit01")]
LADY = "female_casualsuit01"
BLOUSE = "female_elegantsuit01"
KNIT, WOOL, CARGO, TUCKED = "toigo_fisherman_sweater", "toigo_wool_pants", "cortu_cargo_pants", "toigo_basic_tucked_t-shirt"


def man(age, race, skin, hair, dye, clothes, **more):
    return dict(dict(gender=1, age=age, race=race, height=0.5, tall=1.77, weight=0.5, muscle=0.55, skin=skin, eyes="brown", brows="eyebrow010", hair=hair, dye=dye, clothes=clothes), **more)


def woman(age, race, skin, hair, dye, clothes, **more):
    return dict(dict(gender=0, age=age, race=race, height=0.5, tall=1.65, weight=0.48, muscle=0.5, skin=skin, eyes="brown", brows="eyebrow001", hair=hair, dye=dye, clothes=clothes), **more)


PEOPLE = {
    "varga": woman(0.66, {C: 0.8, A: 0.2}, "middleage_caucasian_female", "ponytail01", "3a2a22", [WORK, "shoes03"], tone="f0dccb", tall=1.72),
    "ana": woman(0.52, {C: 1}, "young_caucasian_female", "long01", "3a241a", [BLOUSE, "toigo_ballet_flats"], tone="efd2bb", rescued=True),
    "samuel": man(0.60, {F: 1}, "middleage_african_male", "short01", "15110f", [KNIT, WOOL, "shoes04"], weight=0.56, tone="ffeadc", tall=1.80, rescued=True),
    "nora": woman(0.56, {C: 0.5, F: 0.3, A: 0.2}, "middleage_caucasian_female", "toigo_curled_under_bob", "1d1614", [KNIT, CARGO, "toigo_ankle_boots_male"], tone="d6ab8c", rescued=True),
    "mina": woman(0.50, {A: 0.8, C: 0.2}, "young_asian_female", "ponytail01", "17110f", [STRIPE, "shoes05"], tall=1.60),
    "theo": man(0.50, {C: 1}, "young_caucasian_male", "short02", "4e3824", [JACKET, "shoes01"], eyes="blue", tall=1.79),
    "sofia": woman(0.50, {C: 1}, "young_caucasian_female2", "toigo_blunt_bob", "4a2213", [LADY, "shoes05"], eyes="green", tall=1.68),
    "jeanne": woman(0.94, {C: 1}, "old_caucasian_female", "toigo_inverted_bob", "9a9791", [KNIT, WOOL, "shoes01"], eyes="blue", weight=0.55, glasses=True, tall=1.57),
    "marc": man(0.93, {C: 1}, "old_caucasian_male", "short04", "7f7b75", [STRIPE, "shoes01"], eyes="grey", weight=0.58, tall=1.72),
    "ines": woman(0.54, {C: 0.4, F: 0.4, A: 0.2}, "middleage_caucasian_female", "braid01", "18110f", [BLOUSE, "toigo_ballet_flats"], tone="c79a7a", glasses=True),
    "veilleur": man(0.62, {C: 1}, "middleage_caucasian_male", "short02", "4a3423", [WORK, "shoes03"], eyes="brownlight", weight=0.56),
    "magasinier": man(0.80, {C: 1}, "old_caucasian_male", "short01", "5d5148", [OVERALL, "shoes02"], weight=0.68, tall=1.73),
    "debusqueur": man(0.70, {C: 1}, "middleage_caucasian_male", "short04", "2c2826", [JACKET, "toigo_ankle_boots_male"], eyes="grey", weight=0.44, muscle=0.68, tone="e6cdbf", tall=1.84),
    "remi": man(0.58, {C: 0.9, F: 0.1}, "young_caucasian_male2", "short04", "3d322a", [TEE, "shoes06"], tone="ecd0ba"),
    "maelle": woman(0.52, {F: 0.6, C: 0.4}, "young_african_female", "ponytail01", "1c1311", [LADY, "shoes06"], muscle=0.64, tone="fff0e6", tall=1.70),
    "salome": woman(0.70, {F: 0.8, C: 0.2}, "middleage_african_female", "afro01", "191413", [TUCKED, WOOL, "shoes05"], weight=0.56, glasses=True, tone="fff2ea"),
    "duo_a": man(0.48, {F: 1}, "young_african_male", "short01", "120e0d", [TEE, "shoes05"], tall=1.83),
    "duo_b": woman(0.47, {C: 1}, "young_caucasian_female", "long01", "77592f", [STRIPE, "shoes06"], eyes="lightblue", tall=1.67),
    # Nobody the game names: drawn in turn for a face in the crowd.
    "anonyme_1": man(0.64, {A: 1}, "middleage_asian_male", "short01", "191615", [JACKET, "shoes04"], tall=1.72),
    "anonyme_2": woman(0.62, {C: 1}, "middleage_caucasian_female", "toigo_curled_under_bob", "4a3020", [STRIPE, "shoes01"], eyes="green"),
    "anonyme_3": man(0.54, {C: 0.6, A: 0.4}, "young_asian_male", "short02", "201a18", [KNIT, WOOL, "shoes04"], tone="ecd3bd"),
    "anonyme_4": woman(0.58, {A: 1}, "middleage_asian_female", "long01", "161211", [TUCKED, WOOL, "toigo_ballet_flats"], tall=1.61),
    # Rescue crews: one uniform, four people under the helmets.
    "secours_1": man(0.60, {C: 1}, "middleage_caucasian_male", "", "4a3423", [WORK], muscle=0.72, crew=True, tall=1.81),
    "secours_2": woman(0.54, {C: 0.7, F: 0.3}, "young_caucasian_female2", "", "2a1c16", [WORK], muscle=0.66, crew=True, tone="e4c0a4", tall=1.73),
    "secours_3": man(0.54, {F: 1}, "young_african_male", "", "120e0d", [WORK], muscle=0.72, crew=True, tall=1.83),
    "secours_4": man(0.56, {A: 0.7, C: 0.3}, "young_asian_male", "", "191514", [WORK], muscle=0.68, crew=True, tall=1.76),
}

# Threats that were people once: same bodies, pushed further than any person.
# `bend` turns a bone forward and `swell` scales it before the stance is frozen;
# `gear` names what build_people.py adds; `crust` is the deposit laid on skin and cloth.
CREATURES = {
    "noye": man(0.86, {C: 1}, "old_caucasian_male", "long01", "8f8b80", ["elvs_crude_t-shirt_male", WOOL], weight=0.0, muscle=0.12, tall=1.85, eyes="grey", tone="b9bdb4",
                face={"head-fat": -0.65, "cheek-volume": -0.65, "eye-scale": 0.4, "chin-jaw-drop": 0.5}, bend={"spine_02": 7, "spine_03": 9, "neck_01": 8}, crust=("a8a294", 0.55, 0.0)),
    "porteur": man(0.78, {C: 1}, "old_caucasian_male", "", "2a201a", [OVERALL], weight=0.86, muscle=1.0, tall=2.05, eyes="brown", tone="8f8a80",
                   face={"head-fat": 0.5, "chin-width": 0.65, "eye-scale": -0.65}, bend={"spine_01": 14, "spine_02": 16, "spine_03": 14, "neck_01": -14, "head": -16},
                   swell={"upperarm": 1.34, "lowerarm": 1.12, "head": 0.86, "thigh": 0.94}, gear="bagages", crust=("4a4034", 0.62, 0.0)),
    "sillage": man(0.55, {C: 1}, "old_caucasian_male", "", "2a201a", ["male_elegantsuit01", "shoes03"], weight=0.08, muscle=0.2, tall=1.77, tone="9d9c98",
                   bend={"spine_03": 5}, swell={"upperarm": 1.08, "lowerarm": 1.12}, gear="camera", crust=("20262a", 0.2, 0.0)),
    "penitent": man(0.80, {C: 1}, "old_caucasian_male", "", "14100e", ["donitz_monk_robe", "donitz_monk_robe_hood"], weight=0.3, muscle=0.95, tall=2.22, tone="7a4f42",
                    bend={"spine_02": 8, "spine_03": 10, "neck_01": 6}, swell={"upperarm": 1.10, "lowerarm": 1.12}, gear="chaines", crust=("1b1310", 0.55, 1.0)),
}
