/// The copy of the API's category rules (`GET /api/reports/category-rules`)
/// this app ships with, used until the API's own arrive. The API and the web
/// hold the same file: change it there first.
const String bundledReportCategoryRules = r'''
{
  "version": 1,
  "fallback": "Other",
  "categories": [
    { "name": "Safety", "words": [
      "security", "insecure", "unsafe", "danger", "dangers", "dangerous", "hazard", "hazards", "hazardous", "toxic",
      "poison", "poisoned", "poisonous", "crime", "criminal", "criminals", "theft", "thief", "thieves", "steal",
      "stealing", "stolen", "robbery", "robberies", "robber", "robbers", "robbed", "mugging", "mugged", "burglary",
      "burglar", "burglars", "vandalism", "vandalised", "vandalized", "armed", "assault", "assaulted", "rape", "raped",
      "molest", "molested", "abuse", "abused", "kidnap", "kidnapped", "kidnapping", "violence", "violent", "harassment",
      "harassed", "harassing", "weapon", "weapons", "gun", "guns", "gunshot", "gunshots", "shooting", "shot",
      "knife", "stabbed", "stabbing", "fight", "fights", "fighting", "attack", "attacked", "attacks", "threat",
      "threats", "threatened", "threatening", "fire", "fires", "burning", "smoke", "explosion", "explosions", "explode",
      "exploded", "gas leak", "accident", "accidents", "crash", "crashed", "crashes", "collision", "speeding", "knocked down",
      "stray", "animal", "animals", "bite", "bites", "bitten", "bit", "rabid", "aggressive", "snake",
      "snakes", "bees", "collapse", "collapsed", "collapsing", "electrocute", "electrocuted", "electrocution", "shock", "shocked",
      "injury", "injuries", "injured", "hurt", "bleeding", "unconscious", "drowning", "drowned", "drown", "trapped",
      "fell into", "fallen into", "dead body", "corpse", "emergency", "unprotected", "uncovered", "exposed", "bare", "naked",
      "downed", "dangling", "hanging", "sparking", "sparks", "faulty", "open manhole", "open manholes", "missing manhole cover"
    ] },
    { "name": "Sanitation", "words": [
      "sanitation", "unsanitary", "insanitary", "hygiene", "waste", "garbage", "trash", "dump", "dumps", "dumped",
      "dumping", "dumpsite", "refuse", "rubbish", "litter", "littered", "littering", "filth", "filthy", "dirt",
      "dirty", "borla", "sewage", "sewer", "sewers", "sewerage", "septic", "toilet", "toilets", "latrine",
      "latrines", "urine", "urinating", "faeces", "feces", "open defecation", "defecation", "defecating", "smell", "smells",
      "smelling", "smelly", "stench", "stink", "stinks", "stinking", "odor", "odour", "disposal", "bin",
      "bins", "dustbin", "dustbins", "skip container", "overflow", "overflows", "overflowing", "fly", "flies", "rat",
      "rats", "mice", "mosquito", "mosquitoes", "mosquitos", "cockroaches", "maggots", "stagnant", "stagnant water", "choked",
      "clogged", "blocked drain", "blocked drains", "blocked gutter", "blocked gutters", "choked gutter", "choked gutters", "choked drain", "choked drains", "dead",
      "dead animal", "dead animals", "carcass"
    ] },
    { "name": "Infrastructure", "words": [
      "road", "roads", "roadside", "pothole", "potholes", "street", "streets", "sidewalk", "sidewalks", "pavement",
      "pavements", "walkway", "walkways", "footpath", "footbridge", "speed bump", "speed ramp", "bridge", "bridges", "railing",
      "railings", "culvert", "culverts", "manhole", "manholes", "junction", "drain", "drains", "drainage", "gutter",
      "gutters", "flood", "floods", "flooded", "flooding", "erosion", "light", "lights", "lighting", "streetlight",
      "streetlights", "lamp", "lamps", "bulb", "bulbs", "water", "tap", "taps", "pipe", "pipes",
      "pipeline", "pipelines", "borehole", "boreholes", "standpipe", "leak", "leaks", "leaking", "leakage", "burst",
      "electricity", "power", "outage", "outages", "blackout", "dumsor", "transformer", "transformers", "cable", "cables",
      "wire", "wires", "wiring", "pole", "poles", "hydrant", "fire hydrant", "traffic", "signal", "signals",
      "signpost", "signposts", "road sign", "construction", "building", "buildings", "roof", "roofs", "wall", "walls"
    ] }
  ]
}
''';
