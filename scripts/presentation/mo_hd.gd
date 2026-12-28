extends RefCounted
const Sheets=preload("res://scripts/presentation/action_sheets.gd")
## Display-only supplement. All contact and command state remains external.
const FILES:=["hero","ape","bird","stride/stride","stride/push","stride/march","stride/lunge","stride/exchange","pivot/about","pivot/center","pivot/seat","plant/support","plant/toe","chain/jab","chain/elbow","chain/kick","chain/rail","chain/upper","chain/land","chain/deploy","chain/wheel","chain/assist","reverse3/drive","defense/brace","defense/fall","defense/recover","defense/fly","defense/sentinel","defense/stagger","air/jump","air/boots","air/touch","air/burst","air/ground","air/catch","air/bridge","chain_r2/bent","chain_r2/cover","ward/unseal","ward/shield","ward/watch","service/strain","service/offline","service/recall"]
const SIZE:=[Vector2i(320,352),Vector2i(352,320),Vector2i(384,400),Vector2i(448,464),Vector2i(400,384),Vector2i(416,352),Vector2i(416,352),Vector2i(448,416),Vector2i(464,448),Vector2i(496,608),Vector2i(464,448),Vector2i(480,384),Vector2i(480,464),Vector2i(448,384),Vector2i(448,384),Vector2i(464,368),Vector2i(448,384),Vector2i(448,384),Vector2i(448,384),Vector2i(592,384),Vector2i(480,384),Vector2i(416,336),Vector2i(448,448),Vector2i(384,368),Vector2i(496,384),Vector2i(464,384),Vector2i(496,400),Vector2i(496,448),Vector2i(448,448),Vector2i(368,384),Vector2i(400,384),Vector2i(384,384),Vector2i(464,432),Vector2i(448,448),Vector2i(464,448),Vector2i(384,368),Vector2i(432,448),Vector2i(576,384),Vector2i(384,352),Vector2i(384,384),Vector2i(416,448),Vector2i(368,320),Vector2i(368,320),Vector2i(368,352)]
const PIN:=[Vector2i(168,336),Vector2i(176,310),Vector2i(192,224),Vector2i(224,456),Vector2i(220,370),Vector2i(208,340),Vector2i(208,340),Vector2i(232,404),Vector2i(246,436),Vector2i(248,600),Vector2i(246,436),Vector2i(256,370),Vector2i(236,456),Vector2i(204,370),Vector2i(204,370),Vector2i(172,356),Vector2i(204,370),Vector2i(204,370),Vector2i(204,370),Vector2i(160,370),Vector2i(178,374),Vector2i(205,328),Vector2i(217,439),Vector2i(202,356),Vector2i(248,371),Vector2i(226,371),Vector2i(248,387),Vector2i(248,438),Vector2i(238,435),Vector2i(197,368),Vector2i(186,370),Vector2i(194,367),Vector2i(228,422),Vector2i(202,438),Vector2i(230,433),Vector2i(184,356),Vector2i(166,436),Vector2i(330,374),Vector2i(193,342),Vector2i(194,370),Vector2i(227,437),Vector2i(190,311),Vector2i(194,311),Vector2i(194,343)]
const PIXELS:=[6.46,5.91,1.0]
const ROWS:=[3,3,3,6,3,3,3,2,5,1,2,2,1,3,3,3,3,3,3,2,2,3,1,3,3,3,3,2,2,3,3,3,1,2,2,3,2,2,3,2,2,3,3,3]
# Source page, cell, native root, pixels/unit and mechanical fist center.
const MOVEMENT:=[
	["runA",0,228,418,7.65,153,263],
	["runA",1,232,418,7.74,160,260],
	["runA",2,219,419,7.8,220,257],
	["runA",3,210,420,7.86,239,252],
	["bridge",1,224,435,8.75,243,242],
	["bridge",2,191,430,8.57,295,227],
	["runA",4,196,419,7.61,352,208],
	["runA",5,183,419,7.57,348,201],
	["runA",6,191,428,7.62,358,193],
	["bridge",4,201,442,8.44,352,182],
	["bridge",5,214,435,8.31,353,183],
	["runC",0,227,429,8.04,345,198],
	["runC",1,231,425,8.11,341,198],
	["cross",0,231,438,8.62,339,202],
	["cross",1,237,436,8.57,337,207],
	["cross",2,226,436,8.53,298,224],
	["cross",3,218,436,8.45,227,254],
	["cross",4,215,434,8.31,216,255],
	["cross",5,221,433,8.16,187,256],
	["cross",7,219,450,8.21,143,258],
	["bridge",6,205,449,8.5,145,252],
	["bridge",7,216,440,8.42,126,248],
	["push",0,192,342,6.82,170,180],
	["push",1,173,342,6.72,121,198],
	["push",2,167,343,6.78,142,198],
	["push",4,191,346,6.99,193,164],
	["push",5,189,345,6.94,127,181],
	["push",6,218,344,6.92,177,170],
	["push",7,172,343,6.94,175,184],
	["push",8,175,347,6.91,177,181],
	["push",9,181,347,6.93,164,179],
	["push",10,178,347,6.93,164,185],
	["push",11,180,347,6.93,158,186],
	["push",3,190,347,6.8,133,184],
	["park",0,266,424,8.12,350,171],
	["park",1,262,424,8.03,321,210],
	["park",2,259,425,8.06,267,248],
	["park",3,259,425,8.05,256,252],
	["park",4,252,426,8.04,246,248],
	["park",5,245,426,8.06,241,248],
	["park",6,237,426,8.06,240,244],
	["park",7,237,426,8.09,224,247],
	["about",0,214,424,8.76,190,224],
	["about",1,214,424,8.76,161,222],
	["fold",0,216,426,8.82,202,215],
	["fold",1,216,426,8.84,196,183],
	["fold",2,216,426,8.88,179,180],
	["fold",3,216,426,8.91,192,180],
	["fold",4,216,426,8.92,245,180],
	["fold",5,216,426,8.92,240,187],
	["fold",6,216,426,8.81,235,218],
	["fold",7,216,426,8.8,242,219],
	["center",0,329,597,12.59,311,234],
	["center",1,281,596,12.67,263,243],
	["center",2,332,594,12.72,312,249],
	["center",3,288,594,12.64,280,253],
	["seat",0,241,428,8.66,125,239],
	["seat",1,234,428,8.54,122,235],
	["seat",2,238,427,8.48,181,232],
	["seat",3,237,428,8.37,194,246],
	["seat",4,240,429,8.6,353,172],
	["seat",5,241,429,8.49,348,187],
	["seat",6,226,429,8.4,222,235],
	["seat",7,233,429,8.24,210,244],
	["runB",1,239,426,8.17,365,179],
	["runA",7,185,397,6.99,344,185],
	["runB",0,230,433,8.19,355,191],
	["jab",0,179,341,6.82,160,176],
	["jab",1,171,341,6.81,89,174],
	["jab",2,158,342,6.88,86,149],
	["jab",3,134,343,6.96,148,178],
	["jab",4,133,336,6.96,198,149],
	["jab",5,130,335,6.97,231,139],
	["jab",6,127,337,6.95,267,136],
	["jab",7,114,334,6.85,325,127],
	["jab",8,128,348,6.98,288,134],
	["jab",9,158,348,6.95,161,149],
	["jab",10,170,348,6.92,158,170],
	["jab",11,176,348,6.99,161,90],
	["elbow",0,186,347,7,185,108],
	["elbow",1,170,346,7.02,268,105],
	["elbow",2,169,346,6.98,189,118],
	["elbow",3,155,346,7.01,226,145],
	["elbow",4,154,347,7.03,243,114],
	["elbow",5,143,345,7.04,242,143],
	["elbow",6,126,346,7.07,270,142],
	["elbow",7,114,343,7.15,296,143],
	["elbow",8,144,347,7.08,254,153],
	["elbow",9,170,347,7.03,206,129],
	["elbow",10,176,348,7.04,200,129],
	["elbow",11,177,348,7.05,146,224],
	["kick",0,161,339,7.19,197,260],
	["kick",1,166,339,7.23,165,311],
	["kick",2,97,344,7.19,96,314],
	["kick",3,125,341,7.21,124,315],
	["kick",4,132,331,7.15,133,301],
	["kick",5,95,329,7.1,95,301],
	["kick",6,77,328,7.07,77,301],
	["kick",7,96,327,7.04,95,301],
	["kick",8,119,327,7.04,119,301],
	["kick",9,100,325,7.05,98,300],
	["kick",10,98,327,7.12,82,303],
	["kick",11,166,332,7.14,106,205],
	["rail",0,175,339,6.96,190,259],
	["rail",1,173,338,6.94,175,186],
	["rail",2,166,338,6.89,106,155],
	["rail",3,153,339,6.95,87,128],
	["rail",4,146,338,6.95,82,140],
	["rail",5,132,337,6.88,196,147],
	["rail",6,120,338,6.87,265,150],
	["rail",7,108,338,6.87,317,150],
	["rail",8,127,341,6.84,302,163],
	["rail",9,145,344,6.79,190,166],
	["rail",10,165,347,6.76,159,173],
	["rail",11,180,347,6.76,164,169],
	["upper",0,184,345,6.94,189,192],
	["upper",1,175,345,6.94,184,267],
	["upper",2,171,345,6.94,181,316],
	["upper",3,168,347,6.94,182,327],
	["upper",4,169,343,6.96,205,279],
	["upper",5,160,343,6.95,156,215],
	["upper",6,145,343,6.97,157,189],
	["upper",7,136,343,6.99,267,138],
	["upper",8,127,352,6.98,283,137],
	["upper",9,121,352,6.91,286,101],
	["upper",10,116,352,6.88,297,68],
	["upper",11,119,347,6.85,302,47],
	["land",0,148,360,6.76,286,36],
	["land",1,166,356,6.7,238,61],
	["land",2,172,347,6.66,222,78],
	["land",3,176,357,6.69,170,151],
	["land",4,184,336,6.6,191,140],
	["land",5,181,360,6.59,173,171],
	["land",6,158,345,6.6,162,229],
	["land",7,155,344,6.6,150,296],
	["land",8,162,347,6.66,166,224],
	["land",9,169,347,6.69,172,197],
	["land",10,172,347,6.72,177,164],
	["land",11,176,347,6.71,165,188],
	["deploy",0,123,352,7.49,370,156],
	["deploy",1,123,352,7.49,400,156],
	["deploy",2,123,352,7.49,440,156],
	["deploy",3,123,352,7.49,500,156],
	["deploy",4,123,352,7.49,513,156],
	["deploy",5,123,352,7.49,495,156],
	["deploy",6,123,352,7.49,436,156],
	["deploy",7,123,352,7.49,371,156],
	["wheel",0,159,376,7.84,160,347],
	["wheel",1,160,376,7.84,161,347],
	["wheel",2,161,376,7.84,162,347],
	["wheel",3,162,376,7.84,163,347],
	["wheel",4,159,376,7.84,160,347],
	["wheel",5,160,376,7.84,161,347],
	["wheel",6,161,376,7.84,162,347],
	["wheel",7,162,376,7.84,163,347],
	["drive",2,208,414,7.95,361,182],
	["drive",6,218,432,8.06,357,184],
	["drive",3,199,414,7.95,361,182],
	["drive",5,218,437,8,357,184],
	["brace",0,184,349,7.02,161,191],
	["brace",1,184,349,7.02,182,145],
	["brace",2,184,348,7.02,213,120],
	["brace",3,184,349,7.02,227,95],
	["brace",4,184,349,7.02,233,97],
	["brace",5,184,349,7.02,236,110],
	["brace",6,184,349,7.02,234,119],
	["brace",7,184,349,7.02,231,101],
	["brace",8,184,349,7.02,225,95],
	["brace",9,184,349,7.02,185,127],
	["brace",10,184,349,7.02,174,177],
	["brace",11,184,349,7.02,151,194],
	["fall",0,190,381,6.62,166,221],
	["fall",1,190,382,6.66,96,220],
	["fall",2,191,383,6.71,92,221],
	["fall",3,193,384,6.66,83,238],
	["fall",4,201,379,6.64,94,283],
	["fall",5,185,383,6.64,69,349],
	["fall",6,172,383,6.66,71,351],
	["fall",7,160,379,6.65,124,352],
	["fall",8,181,312,6.3,158,289],
	["fall",9,167,313,6.17,150,293],
	["fall",10,152,313,6.02,137,290],
	["fall",11,153,313,6,151,289],
	["recover",0,181,310,5.98,178,289],
	["recover",1,176,312,6.05,151,285],
	["recover",2,169,311,6.14,103,284],
	["recover",3,147,314,6.23,75,288],
	["recover",4,171,316,6.42,97,296],
	["recover",5,170,317,6.5,98,294],
	["recover",6,159,317,6.42,87,297],
	["recover",7,167,313,6.4,83,269],
	["recover",8,188,327,6.5,144,257],
	["recover",9,171,327,6.61,153,220],
	["recover",10,165,328,6.67,137,173],
	["recover",11,160,328,6.75,151,157],
	["fly",0,177,393,6.89,150,220],
	["fly",1,173,376,6.87,100,220],
	["fly",2,168,366,6.82,94,234],
	["fly",3,178,360,6.79,80,260],
	["fly",4,190,363,6.72,99,296],
	["fly",5,169,367,6.68,88,346],
	["fly",6,159,382,6.71,102,356],
	["fly",7,158,385,6.67,134,355],
	["fly",8,179,315,6.4,164,294],
	["fly",9,170,315,6.2,139,291],
	["fly",10,156,314,6.07,146,292],
	["fly",11,154,315,6,143,288],
	["sentinel",0,218,403,5.35,121,305],
	["sentinel",1,217,402,5.35,158,192],
	["sentinel",2,216,401,5.36,107,192],
	["sentinel",3,205,401,5.36,130,180],
	["sentinel",4,222,426,5.36,118,225],
	["sentinel",5,218,426,5.35,75,257],
	["sentinel",6,211,426,5.35,106,229],
	["sentinel",7,205,426,5.34,65,259],
	["stagger",0,231,429,8.39,209,217],
	["stagger",1,231,429,8.39,213,218],
	["stagger",2,240,429,8.38,157,232],
	["stagger",3,243,429,8.37,136,243],
	["stagger",4,240,429,8.36,216,212],
	["stagger",5,232,429,8.35,204,214],
	["stagger",6,222,429,8.33,198,219],
	["stagger",7,222,429,8.33,199,226],
	["jump",0,154,346,6.4,102,188],
	["jump",1,159,346,6.35,98,173],
	["jump",2,170,345,6.31,100,155],
	["jump",3,171,333,6.27,103,146],
	["jump",4,166,339,6.28,107,156],
	["jump",5,168,337,6.31,111,155],
	["jump",6,168,344,6.34,93,161],
	["jump",7,171,346,6.34,91,173],
	["jump",8,171,349,6.34,90,178],
	["jump",9,170,347,6.34,91,181],
	["jump",10,170,348,6.34,91,184],
	["jump",11,171,354,6.34,92,196],
	["boots",0,167,344,6.57,137,166],
	["boots",1,165,344,6.54,128,166],
	["boots",2,162,344,6.57,123,167],
	["boots",3,156,344,6.59,127,177],
	["boots",4,155,344,6.61,119,167],
	["boots",5,157,344,6.61,122,168],
	["boots",6,159,345,6.61,124,172],
	["boots",7,162,345,6.6,118,171],
	["boots",8,166,347,6.58,121,178],
	["boots",9,166,347,6.57,118,173],
	["boots",10,168,349,6.56,123,183],
	["boots",11,169,352,6.56,128,185],
	["touch",0,174,351,6.8,96,150],
	["touch",1,169,346,6.82,100,174],
	["touch",2,174,345,6.84,201,309],
	["touch",3,175,348,6.81,188,326],
	["touch",4,174,349,6.82,180,325],
	["touch",5,175,349,6.81,180,330],
	["touch",6,175,344,6.83,149,253],
	["touch",7,175,344,6.85,137,213],
	["touch",8,175,345,6.86,152,209],
	["touch",9,175,346,6.87,153,196],
	["touch",10,175,345,6.89,159,188],
	["touch",11,181,345,6.91,161,175],
	["burst",2,219,408,7.44,342,209],
	["burst",3,224,402,7.46,349,200],
	["burst",4,229,405,7.49,340,207],
	["burst",5,232,417,7.52,339,205],
	["ground",0,184,424,8.25,141,226],
	["ground",1,185,424,8.25,141,226],
	["ground",2,185,424,8.25,141,226],
	["ground",3,186,424,8.25,141,226],
	["ground",4,184,425,8.25,141,226],
	["ground",5,185,425,8.25,141,226],
	["ground",6,185,426,8.25,141,226],
	["ground",7,186,425,8.25,141,226],
	["catch",0,228,419,8.15,343,181],
	["catch",1,225,418,8.17,328,196],
	["catch",2,215,418,8.18,250,220],
	["catch",3,228,415,8.23,205,232],
	["catch",4,225,418,8.2,209,213],
	["catch",5,219,422,8.16,208,231],
	["catch",6,215,413,8.1,334,192],
	["catch",7,219,412,8.1,357,189],
	["bridge",0,181,330,7.25,155,205],
	["bridge",1,181,330,7.22,161,261],
	["bridge",2,181,333,7.21,191,300],
	["bridge",3,181,334,7.18,193,316],
	["bridge",4,170,339,6.94,132,138],
	["bridge",5,168,339,6.94,130,142],
	["bridge",6,165,339,6.94,129,145],
	["bridge",7,162,339,6.94,132,147],
	["bridge",8,157,349,7.12,196,139],
	["bridge",9,157,349,7.13,205,170],
	["bridge",10,157,348,7.14,272,194],
	["bridge",11,157,349,7.14,290,193],
	["bent",0,155,423,8.89,208,255],
	["bent",1,156,423,8.89,220,218],
	["bent",2,156,423,8.89,294,184],
	["bent",3,156,423,8.89,322,201],
	["bent",4,156,423,8.89,367,182],
	["bent",5,156,423,8.89,312,194],
	["bent",6,157,423,8.89,256,187],
	["bent",7,157,423,8.89,212,249],
	["unseal",0,182,341,4.89,182,298],
	["unseal",1,186,338,4.9,184,262],
	["unseal",2,174,338,4.92,155,253],
	["unseal",3,185,338,4.93,119,303],
	["unseal",4,194,327,4.93,127,307],
	["unseal",5,187,328,4.93,155,196],
	["unseal",6,175,328,4.9,156,116],
	["unseal",7,179,328,4.9,134,130],
	["unseal",8,191,302,4.9,126,240],
	["unseal",9,183,302,4.9,138,223],
	["unseal",10,182,302,4.9,182,235],
	["unseal",11,176,304,4.9,176,258],
	["shield",0,232,404,5.42,201,205],
	["shield",1,232,404,5.42,205,191],
	["shield",2,233,404,5.42,206,182],
	["shield",3,233,404,5.42,204,174],
	["shield",4,233,405,5.42,204,181],
	["shield",5,233,405,5.42,206,194],
	["shield",6,234,405,5.42,208,205],
	["shield",7,234,405,5.42,206,209],
	["watch",0,223,429,8.65,283,138],
	["watch",1,223,429,8.65,283,145],
	["watch",2,224,429,8.65,285,154],
	["watch",3,224,429,8.65,283,158],
	["watch",4,223,429,8.65,285,164],
	["watch",5,223,429,8.65,284,159],
	["watch",6,224,429,8.65,283,148],
	["watch",7,225,429,8.65,282,143],
]
const PARTNER:=[
	["march",11,179,302,6.05,181,267,313,271],
	["march",0,190,307,6.08,199,261,305,281],
	["march",1,208,307,6.1,197,237,305,280],
	["march",2,224,307,6.16,195,213,308,281],
	["march",3,223,306,6.18,233,219,293,284],
	["march",4,217,301,6.13,297,269,246,233],
	["march",5,191,300,6.14,240,271,305,269],
	["march",6,169,300,6.12,199,256,300,272],
	["march",7,176,300,6.18,185,224,290,270],
	["march",8,188,299,6.23,188,258,290,185],
	["march",9,194,302,6.18,177,273,304,185],
	["march",10,199,304,6.14,181,277,329,265],
	["lunge",0,188,325,5.99,181,294,306,298],
	["lunge",1,187,325,6.05,85,237,300,294],
	["lunge",2,184,325,6.11,80,202,293,301],
	["lunge",3,184,325,6.06,58,215,303,292],
	["lunge",4,202,316,6.03,92,209,287,211],
	["lunge",5,200,313,5.92,145,178,300,137],
	["lunge",6,177,311,5.82,138,176,309,144],
	["lunge",7,176,314,5.78,142,193,324,161],
	["lunge",8,169,313,5.81,158,201,311,174],
	["lunge",9,173,306,5.83,149,204,283,171],
	["lunge",10,176,308,5.87,176,183,245,174],
	["lunge",11,181,308,5.92,186,177,267,163],
	["exchange",0,231,381,7.69,240,294,373,346],
	["exchange",1,220,384,7.61,280,346,365,341],
	["exchange",2,232,374,7.56,254,284,367,315],
	["exchange",3,237,379,7.8,266,228,372,336],
	["exchange",4,230,390,7.8,244,361,362,267],
	["exchange",5,225,375,7.69,246,306,365,268],
	["exchange",6,241,374,7.55,197,240,388,199],
	["exchange",7,223,376,7.72,249,301,365,319],
	["support",1,233,399,8.01,273,362,369,311],
	["support",2,250,399,8.08,266,362,360,265],
	["support",4,262,401,8.28,254,363,362,246],
	["support",5,296,401,8.15,263,363,381,250],
	["coil",1,240,386,7.75,236,350,363,297],
	["coil",2,222,386,7.78,218,350,334,252],
	["coil",4,220,382,7.89,216,346,318,278],
	["coil",5,208,382,7.83,196,346,323,219],
	["assist",0,179,321,5.98,180,296,286,296],
	["assist",1,187,321,5.98,202,178,287,179],
	["assist",2,193,310,5.95,190,154,288,150],
	["assist",3,193,291,5.92,199,160,283,163],
	["assist",4,191,302,5.91,195,176,279,132],
	["assist",5,185,304,5.89,152,176,292,130],
	["assist",6,179,305,5.88,134,171,291,129],
	["assist",7,166,302,5.76,118,167,321,140],
	["assist",8,178,300,5.86,175,179,298,151],
	["assist",9,185,305,5.89,175,159,277,150],
	["assist",10,187,306,5.91,163,240,290,242],
	["assist",11,183,310,5.96,176,273,288,274],
	["cover",0,195,366,6.54,205,213,300,211],
	["cover",1,197,363,6.55,138,211,312,176],
	["cover",2,206,361,6.53,91,218,339,173],
	["cover",3,244,360,6.53,103,212,380,162],
	["cover",4,307,324,6.53,173,190,445,124],
	["cover",5,286,324,6.51,187,184,410,133],
	["cover",6,234,327,6.51,185,183,334,148],
	["cover",7,190,337,6.53,174,192,300,157],
	["strain",0,183,303,6,173,275,291,274],
	["strain",1,183,301,6,182,271,296,204],
	["strain",2,183,300,6,190,153,282,173],
	["strain",3,182,302,6,205,119,274,105],
	["strain",4,182,302,6,210,146,287,126],
	["strain",5,182,303,6,165,184,279,195],
	["strain",6,178,304,6.02,186,266,283,210],
	["strain",7,182,307,6.02,173,280,285,281],
	["strain",8,184,304,6.02,172,281,304,280],
	["strain",9,184,304,6.02,174,280,293,281],
	["strain",10,184,304,6.02,177,280,290,280],
	["strain",11,183,303,6,173,275,291,275],
	["offline",0,184,303,6.03,172,279,295,278],
	["offline",1,184,303,6.03,173,279,295,278],
	["offline",2,184,303,6.03,174,279,295,278],
	["offline",3,184,303,6.03,175,279,295,278],
	["offline",4,184,304,6.03,172,279,295,278],
	["offline",5,184,304,6.03,173,279,295,278],
	["offline",6,184,304,6.03,174,279,295,278],
	["offline",7,184,304,6.03,175,279,295,278],
	["offline",8,184,304,6.03,172,279,295,278],
	["offline",9,184,304,6.03,173,279,295,278],
	["offline",10,184,304,6.03,174,279,295,278],
	["offline",11,184,304,6.03,175,279,295,278],
	["recall",0,187,335,6.15,203,300,297,292],
	["recall",1,187,328,6.17,192,293,285,288],
	["recall",2,189,328,6.16,218,182,283,193],
	["recall",3,190,312,6.11,216,156,282,154],
	["recall",4,192,313,6.12,218,148,290,159],
	["recall",5,193,306,6.09,208,156,285,155],
	["recall",6,179,307,6.11,195,162,257,170],
	["recall",7,170,330,6.14,189,192,263,193],
	["recall",8,179,322,6.15,211,174,275,181],
	["recall",9,181,312,6.15,217,212,275,189],
	["recall",10,181,307,6.12,194,277,291,271],
	["recall",11,181,309,6.12,176,278,289,276],
]
const HERO_FLOOR:=[323,323,323,323,323,323,323,323,324,324,324,324]
const APE_FLOOR:=[295,295,295,294,293,293,293,293,294,294,294,295]
const APE_BASE:=[185,185,185,185,187,187,187,188,189,189,188,185]
const JEWELS:=[Vector2i(249,219),Vector2i(248,219),Vector2i(248,216),Vector2i(248,215),
	Vector2i(247,183),Vector2i(248,184),Vector2i(248,184),Vector2i(248,184),
	Vector2i(248,185),Vector2i(247,185),Vector2i(249,188),Vector2i(248,188)]
const KNUCKLES:=[Vector4i(197,174,286,135),Vector4i(185,154,280,133),Vector4i(184,137,275,129),
	Vector4i(184,119,274,121),Vector4i(184,107,275,118),Vector4i(181,101,276,116),Vector4i(185,115,273,118),
	Vector4i(186,123,272,121),Vector4i(188,149,280,132),Vector4i(185,161,285,136),Vector4i(185,173,284,140),Vector4i(184,181,283,141)]
const GUARD:=[0,1,2,3,4,5,6,7,8,9,10,4,3,2,1,11]
static var images:Dictionary={}
static var painted:Dictionary={}
static var folder:String=""
static func base(group:int,n:int)->Vector2i:
	if group==0:return Vector2i(201,HERO_FLOOR[n])
	if group==1:return Vector2i(APE_BASE[n],APE_FLOOR[n])
	return JEWELS[n]-Vector2i(58,0)

static func bank(group:int,n:int)->int:
	if group==1 and n>=96:return 43
	if group==1 and n>=84:return 42
	if group==1 and n>=72:return 41
	if group==0 and n>=331:return 40
	if group==0 and n>=323:return 39
	if group==0 and n>=311:return 38
	if group==1 and n>=64:return 37
	if group==0 and n>=303:return 36
	if group==0 and n>=291:return 35
	if group==0 and n>=283:return 34
	if group==0 and n>=275:return 33
	if group==0 and n>=271:return 32
	if group==0 and n>=259:return 31
	if group==0 and n>=247:return 30
	if group==0 and n>=235:return 29
	if group==0 and n>=227:return 28
	if group==0 and n>=219:return 27
	if group==0 and n>=207:return 26
	if group==0 and n>=195:return 25
	if group==0 and n>=183:return 24
	if group==0 and n>=171:return 23
	if group==0 and n>=167:return 22
	if group==1 and n>=52:return 21
	if group==0 and n>=159:return 20
	if group==0 and n>=79:return 13+(n-79)/12
	if group==0 and n>=76:return 12
	if group==1 and n>=44:return 11
	if group==1 and n>=36:return 7
	if group==1 and n>=12:return 5 if n<24 else 6
	if group==0 and n>=46:return 8 if n<64 else 9 if n<68 else 10
	if group==0 and n>=12:return 3 if n<34 else 4
	return group

static func local_index(group:int,n:int)->int:
	if group==41:return n-72
	if group==42:return n-84
	if group==43:return n-96
	if group==38:return n-311
	if group==39:return n-323
	if group==40:return n-331
	if group==37:return n-64
	if group==36:return n-303
	if group==29:return n-235
	if group==30:return n-247
	if group==31:return n-259
	if group==32:return n-271
	if group==33:return n-275
	if group==34:return n-283
	if group==35:return n-291
	if group==23:return n-171
	if group==24:return n-183
	if group==25:return n-195
	if group==26:return n-207
	if group==27:return n-219
	if group==28:return n-227
	if group==22:return n-167
	if group==21:return n-52
	if group==20:return n-159
	if group>=13:return (n-79)%12
	if group==12:return n-76
	if group==11:return n-44
	if group==10:return n-68
	if group==8:return n-46
	if group==9:return n-64
	if group==7:return n-36
	if group==5:return n-12
	if group==6:return n-24
	if group==3:return n-12
	if group==4:return n-34
	return n

static func src(group:int,n:int)->Rect2:
	n=local_index(group,n)
	return Rect2(Vector2i(n%4,n/4)*SIZE[group],SIZE[group])

static func dst(group:int,n:=0)->Rect2:
	var px:float=PIXELS[group] if group<3 else PARTNER[n-12][4] if group in [5,6,7,11,21,37,41,42,43] else MOVEMENT[n-12][4]
	return Rect2(-Vector2(PIN[group])/px,Vector2(SIZE[group])/px)

static func load_page(group:int)->Texture2D:
	if not images.has(group):
		if folder.is_empty():folder=Sheets.ROOT+"/MoHD/"
		var image:=Sheets.image(folder+FILES[group]+"_atlas.png")
		assert(image and image.get_size()==SIZE[group]*Vector2i(4,ROWS[group]))
		image.generate_mipmaps()
		var texture:=ImageTexture.create_from_image(image)
		images[group]=texture
		var smooth:=CanvasTexture.new()
		smooth.diffuse_texture=texture
		smooth.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		painted[group]=smooth
		Sheets.track(images[group],images,[group],Sheets.joint,painted)
	Sheets.use(images[group])
	return images[group]

static func paint(c:CanvasItem,group:int,n:int,origin:Vector2,side:int,tint:=Color.WHITE,pitch:=0.,scale:=1.0)->void:
	group=bank(group,n)
	load_page(group)
	c.draw_set_transform(origin,side*pitch,Vector2(side,1)*scale)
	c.draw_texture_rect_region(painted[group],dst(group,n),src(group,n),tint)
	c.draw_set_transform(Vector2.ZERO)

static func ready(p)->bool:
	return Engine.has_meta("hd_action_sheets") and p.kind==8 and p.health>0 and not p.has_meta(&"intro_art")

const MOVES:=[1,2,3,7,10]
const COMBO:=[
	[79,80,81,82,83,85,86,86,86,87,87,84,88,89,89,0,0,0],
	[91,91,92,92,95,95,94,96,97,98,98,98,98,97,99,100,101,101,79,0,0],
	[103,103,104,104,105,105,106,107,108,109,109,109,159,160,161,162,163,164,165,166,113,114,114,115,116,0,0],
	[115,115,116,116,117,118,119,120,121,122,151,153,154,155,155,156,157,152,158,123,123,124,124,125,125,126,126,0],
	[127,127,128,129,129,130,130,131,131,132,132,133,134,135,136,136,137,137,137,138,138,139,139,140,141,142,143,144,145,145,145,146,146,147,147,148,148,149,149,150,150,150,0,0,0,0],
]
const FOLLOW:=[52,41,53,53,54,54,55,55,64,64,65,65,66,66,67,67,68,68,69,69,70,70,71,71,62,62,63,63]
static func hit_frame(move_id:int,age:int)->int:
	var k:=MOVES.find(move_id)
	if k<0:return -1
	var track:Array=COMBO[k]
	return track[clampi(age-1,0,track.size()-1)]

static func sentinel_slot(p,m)->int:
	if p.kind!=8 or not Engine.has_meta("hd_action_sheets") or p.has_meta(&"intro_art"):return -1
	return m.hd_step.ward

# Near target: original bent-elbow recoil and short cylinders. For a
# mid-distance target cap at whole piston drawings, never chop the fist.
const SHORT_RAIL:=[303,304,305,305,306,307,307,308,308,309,309,310,310,124,124]
static func rail_slot(p,m)->int:
	var n:=hit_frame(7,p.age)
	if p.age<8 or p.age>22:return n
	if m.hd_step.short_rail:return SHORT_RAIL[p.age-8]
	if n not in [151,152,153,154,155,156,157,158]:return n
	var span:int=(p.aim_x-p.x)*p.face
	var limit:=clampf(span-11.,25.,80.)
	for choice in [n,153,152,151,122,121]:
		if MOVEMENT[choice-12][5]-MOVEMENT[choice-12][2] <= (limit-3.9)*MOVEMENT[choice-12][4]:return choice
	return 121

static func pilot_shift(p,m)->Vector2:
	if p.state!=p.State.ATTACK or p.move!=3 or not m.hd_step.planted:return Vector2.ZERO
	var n:=hit_frame(3,p.age)
	var row:Array=MOVEMENT[n-12]
	var x:float=m.hd_step.palm_x-p.x
	# Each palm has its own drawn contact, within 1 native pixel of the pivot.
	if p.age<=20:x-=p.face*float(row[5]-row[2])/row[4]
	if p.age>=21:x*=clampf((23.-p.age)*.33,0.,1.)
	return Vector2(x,0.)

static func pilot_slot(p,m)->int:
	if Engine.has_meta("hd_action_sheets") and p.kind==8 and not p.has_meta(&"intro_art"):
		if m.hd_step.response>=0:return m.hd_step.response
	if not ready(p):return -1
	if p.state==p.State.ATTACK:
		if p.move==7:return rail_slot(p,m)
		return hit_frame(p.move,p.age)
	if p.state!=p.State.FREE or not p.grounded or p.works.repairing():return -1
	if absi(m.hd_step.frame)>=12:return absi(m.hd_step.frame)
	if p.moving:return -1
	if m.hd_step.settle>=0:return m.hd_step.settle*12/52
	return posmod(m.age,52)*12/52

static func pilot_face(m)->int:
	return m.hd_step.face*signi(m.hd_step.frame) if absi(m.hd_step.frame)>=12 else m.facing

const MARCH:=[12,13,14,15,16,17,18,44,45,46,47,23]
const PUNCH:=[24,24,48,48,49,49,50,50,50,50,51,42,29,30,31,31,32,32,33,33,34,34,35,41]
const APPEAL:=[96,97,77,98,99,100,100,101,101,101,102,102,104,103,105,106,107]
const SHOCK:=[73,74,75,75,76,77,78,79,80,81,82,83]
const FOLD:=[73,74,76,77,78,79,84,84,85,85,86,86,88,89,90,91,92,93,94,95]
static func ape_slot(p,tick:int)->int:
	if not Engine.has_meta("hd_action_sheets") or p.kind!=8 or p.has_meta(&"intro_art"):return -1
	var w=p.works
	if w.passive or w.cast:return -1
	if w.action=="损毁" or w.health<=0:return FOLD[clampi(w.age,0,FOLD.size()-1)]
	if w.action=="瘫痪" or w.sleep_ticks>0:
		if w.sleep_ticks<=11:return [0,84,85,86,88,89,90,91,92,93,94,95][maxi(0,w.sleep_ticks)]
		return FOLD[clampi(w.age,0,FOLD.size()-1)]
	if p.health<=0:return [72,73,74,77,78,79,80,81,84,85,86][clampi((30-p.lock)/2,0,10)]
	if w.action=="硬直":return SHOCK[clampi(w.age,0,11)]
	if w.action=="召回":return APPEAL[clampi(w.age,0,16)]
	if not w.operational():return -1
	if w.action=="追击":return FOLLOW[clampi(w.age,0,FOLLOW.size()-1)]
	if w.action=="进击":
		# Phase follows the actual mechanical companion, including changes in speed.
		var path:int=320+(w.x-320)*w.face
		return MARCH[posmod(path,MARCH.size()*3)/3]
	if w.action=="蓄拳":return PUNCH[clampi(w.age,0,23)]
	if w.action in ["架势","待命","跟随"]:return GUARD[posmod(tick,64)/4]
	return -1

static func kite_slot(p,beat:int)->int:
	if not ready(p) or p.has_meta(&"intro_bird"):return -1
	return posmod(beat,24)/2

static func prepare(skin,light,p,i:int,stage:int,m,feet:Vector2,pages:Array)->bool:
	var n:=pilot_slot(p,m)
	if n<0:return false
	var group:=bank(0,n)
	var sheet:=load_page(group)
	if sheet not in pages:pages.append(sheet)
	skin.prepare(light,sheet,src(group,n),dst(group,n),Transform2D(0.,Vector2(pilot_face(m),1.),0.,feet+m.visual_offset+pilot_shift(p,m)),p,i,stage)
	return true