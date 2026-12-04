"""
Writes SuperNovaUI_Forever/Data/StatEffects.lua from Blizzard's own client tables (DB2), exported by wago.tools.

    python tools/gen-stat-effects.py "<folder with the CSV files>" <build>

The folder needs, of one build of the product `wowf` (https://wago.tools/db2/<Table>/csv?build=<version>; the builds are listed at
https://wago.tools/api/builds): TraitDefinition, TraitDefinitionEffectPoints, CurvePoint,
SpellEffect, Talent and TalentTab.

Kept: only what changes how much the stats of a piece of gear are worth to the character, as the game's own ids and numbers:
  AURA_STAT_PERCENT (137)    +x% of some stats; `misc` is the set of stats, one bit each (1 strength, 2 agility, 4 stamina, 8 intellect, 16 spirit)
  AURA_ATTACK_POWER_PERCENT (166)   +x% attack power
A talent's value at each rank comes from the game's trait curves (TraitDefinitionEffectPoints and CurvePoint: rank -> value); a
spell without a curve has one value. Output:
  talents = { [traitDefinitionID] = { { aura, misc, { value of rank 1, rank 2, ... } }, ... } }
(the trait definition id is the `definitionID` that C_Traits gives in the game). Also written:
  tabs = { [traitDefinitionID] = talent tab id }  which of the three talent trees a talent belongs to (the tab with most points is the
specialization); a talent is found through the spell of any of its ranks.
  icons = { [talent tab id] = icon file id }  the icon of each tree, for when the game does not give it
The always-on class spells of the spellbook were
looked at too: in this build none of them scales a stat, so only talents are kept.
"""
import csv
import sys
from collections import defaultdict
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "SuperNovaUI_Forever" / "Data" / "StatEffects.lua"

APPLY_AURA = 6
AURA_STAT_PERCENT, AURA_ATTACK_POWER_PERCENT = 137, 166
KEPT_AURAS = (AURA_STAT_PERCENT, AURA_ATTACK_POWER_PERCENT)


def rows(folder, table):
    with open(folder / f"{table}.csv", encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def number(text):
    value = float(text or 0)
    return int(value) if value == int(value) else round(value, 4)


def stat_misc(row, aura):
    """What the effect applies to: the set of stats (a bit mask) for a percentage of stats, else nothing."""
    return number(row["EffectMiscValue_1"]) if aura == AURA_STAT_PERCENT else 0


def kept_effects_by_spell(folder):
    """{ spellID: { effect index: (aura, misc, value) } } for the effects that scale stats."""
    found = defaultdict(dict)

    for row in rows(folder, "SpellEffect"):
        aura = int(row["EffectAura"] or 0)

        if int(row["Effect"] or 0) == APPLY_AURA and aura in KEPT_AURAS:
            found[int(row["SpellID"])][int(row["EffectIndex"] or 0)] = (aura, stat_misc(row, aura), number(row["EffectBasePointsF"]))

    return found


def curve_values(folder):
    """{ curveID: [value of rank 1, rank 2, ...] }; a curve that skips a rank is left out, never guessed."""
    points = defaultdict(dict)

    for row in rows(folder, "CurvePoint"):
        points[int(row["CurveID"])][int(float(row["Pos_0"]))] = number(row["Pos_1"])

    complete = {}

    for curve, by_rank in points.items():
        if sorted(by_rank) == list(range(1, len(by_rank) + 1)):
            complete[curve] = [by_rank[rank] for rank in sorted(by_rank)]

    return complete


def curves_of_definitions(folder):
    """{ traitDefinitionID: { effect index: curveID } }"""
    found = defaultdict(dict)

    for row in rows(folder, "TraitDefinitionEffectPoints"):
        found[int(row["TraitDefinitionID"])][int(row["EffectIndex"])] = int(row["CurveID"])

    return found


def talents(folder, effects):
    curves, curve_of = curve_values(folder), curves_of_definitions(folder)
    found = {}

    for row in rows(folder, "TraitDefinition"):
        definition, spell = int(row["ID"]), int(row["SpellID"] or 0)
        listed = []

        for index, (aura, misc, value) in sorted(effects.get(spell, {}).items()):
            curve = curve_of.get(definition, {}).get(index)

            if curve is None:
                listed.append((aura, misc, [value]))
            elif curve in curves:
                listed.append((aura, misc, curves[curve]))

        if listed:
            found[definition] = listed

    return found


def tabs_of_definitions(folder):
    """{ traitDefinitionID: talent tab id }, joining a talent's spells (any rank) to the spell of the trait definition."""
    definition_of_spell = {int(row["SpellID"]): int(row["ID"]) for row in rows(folder, "TraitDefinition") if int(row["SpellID"] or 0)}
    found = {}

    for row in rows(folder, "Talent"):
        spells = [row["SpellID"]] + [row[f"SpellRank_{rank}"] for rank in range(9)]

        for spell in (int(text or 0) for text in spells):
            if spell in definition_of_spell:
                found[definition_of_spell[spell]] = int(row["TabID"])

    return found


def lua_values(values):
    return "{ " + ", ".join(str(value) for value in values) + " }"


def icons_of_tabs(folder):
    """{ talent tab id: icon file id } (TalentTab.SpellIconID)."""
    return {int(row["ID"]): int(row["SpellIconID"] or 0) for row in rows(folder, "TalentTab")}


def write(found_talents, tabs, icons, build):
    lines = [
        f"-- Generated by tools/gen-stat-effects.py from Blizzard's client tables (DB2) of build {build}, as exported by wago.tools.",
        "-- Do not edit by hand. Ids and numbers of the game only; see the script for what is kept and what the numbers mean.",
        "-- talents  = { [traitDefinitionID] = { { aura, misc, { value of rank 1, rank 2, ... } }, ... } }",
        "-- tabs     = { [traitDefinitionID] = talent tab id }",
        "-- icons    = { [talent tab id] = icon file id }",
        "local addonName, SN = ...",
        "",
        "SN.StatEffects = {",
        f'    build = "{build}",',
        "    talents = {",
    ]

    for definition, listed in sorted(found_talents.items()):
        effects = ", ".join(f"{{ {aura}, {misc}, {lua_values(values)} }}" for aura, misc, values in listed)
        lines.append(f"        [{definition}] = {{ {effects} }},")

    lines += ["    },", "    tabs = {"]
    ordered = sorted(tabs.items())

    for start in range(0, len(ordered), 8):
        lines.append("        " + " ".join(f"[{definition}]={tab}," for definition, tab in ordered[start:start + 8]))

    lines += ["    },", "    icons = {"]
    ordered_icons = sorted(icons.items())

    for start in range(0, len(ordered_icons), 8):
        lines.append("        " + " ".join(f"[{tab}]={icon}," for tab, icon in ordered_icons[start:start + 8]))

    lines += ["    },", "}", ""]
    OUT.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def main():
    folder = Path(sys.argv[1])
    build = sys.argv[2] if len(sys.argv) > 2 else "unknown"
    effects = kept_effects_by_spell(folder)
    found_talents = talents(folder, effects)
    tabs = tabs_of_definitions(folder)
    write(found_talents, tabs, icons_of_tabs(folder), build)
    print(f"{len(found_talents)} talents that scale stats, {len(tabs)} talents with a tab -> {OUT}")


if __name__ == "__main__":
    main()
