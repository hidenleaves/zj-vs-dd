extends RefCounted
## Local artwork coordinates, measured independently for each cel.
## X,Y of near hand, X,Y of forward hand. Feet and both hands share the same
## coordinate system. No changes to fighter, touch, collision or rollback.
const SIZE:=Vector2i(448,352)
const FOOT:=Vector2i(230,340)
const IDLE:=[
	Vector4i(198,195,313,131), Vector4i(198,189,315,121),
	Vector4i(195,184,314,112), Vector4i(194,175,316,102),
	Vector4i(194,168,316,97), Vector4i(199,174,314,105),
	Vector4i(198,188,313,116), Vector4i(197,193,311,125),
	Vector4i(198,198,312,133), Vector4i(198,200,313,135),
	Vector4i(196,205,312,141), Vector4i(196,207,312,142),
]
const IDLE_BASE:=[323,323,323,323,324,323,324,324,324,324,324,324]
# cel 12-29, 18-tick running loop. 30-34, takeoff.
# Each column stores grips, source origin, raw cell, raw page, and native PPU.
const RUN:=[
	[Vector4i(295,213,444,199),Vector2i(327,433),5,"extend",8.1],
	[Vector4i(267,173,386,163),Vector2i(293,331),1,"front",6.],
	[Vector4i(236,173,355,163),Vector2i(255,328),2,"front",6.],
	[Vector4i(297,168,416,161),Vector2i(325,328),3,"front",6.],
	[Vector4i(270,168,385,161),Vector2i(291,328),4,"front",6.],
	[Vector4i(238,169,354,161),Vector2i(260,328),5,"front",6.],
	[Vector4i(301,171,418,163),Vector2i(320,330),6,"front",6.],
	[Vector4i(272,170,387,163),Vector2i(293,338),7,"front",6.],
	[Vector4i(295,213,444,199),Vector2i(325,435),0,"reach",8.1],
	[Vector4i(295,213,444,199),Vector2i(327,433),2,"extend",8.1],
	[Vector4i(269,174,387,163),Vector2i(295,335),1,"rear",6.],
	[Vector4i(240,173,358,164),Vector2i(264,332),2,"rear",6.],
	[Vector4i(299,169,416,161),Vector2i(329,329),3,"rear",6.],
	[Vector4i(272,169,385,162),Vector2i(288,329),4,"rear",6.],
	[Vector4i(242,169,356,161),Vector2i(258,328),5,"rear",6.],
	[Vector4i(301,172,417,161),Vector2i(320,339),6,"rear",6.],
	[Vector4i(272,170,386,163),Vector2i(292,338),7,"rear",6.],
	[Vector4i(295,213,444,199),Vector2i(325,435),3,"reach",8.1],
	[Vector4i(259,238,396,153),Vector2i(280,466),0,"launch",8.1],
	[Vector4i(257,247,393,190),Vector2i(277,465),1,"launch",8.1],
	[Vector4i(266,250,396,218),Vector2i(286,465),2,"launch",8.1],
	[Vector4i(291,250,409,234),Vector2i(313,477),3,"launch",8.3],
	[Vector4i(290,256,403,246),Vector2i(307,479),4,"launch",8.3],

	[Vector4i(214,167,332,157),Vector2i(234,325),0,"brake",6.0],
	[Vector4i(206,168,320,160),Vector2i(231,325),1,"brake",6.0],
	[Vector4i(197,173,311,158),Vector2i(225,325),2,"brake",6.0],
	[Vector4i(190,170,309,149),Vector2i(219,325),3,"brake",6.0],
	[Vector4i(209,177,322,154),Vector2i(214,327),4,"brake",6.0],
	[Vector4i(198,176,313,143),Vector2i(206,327),5,"brake",5.96],
	[Vector4i(192,175,301,130),Vector2i(200,326),6,"brake",5.92],
	[Vector4i(190,175,299,123),Vector2i(196,326),7,"brake",5.88],
	[Vector4i(201,179,312,126),Vector2i(207,328),8,"brake",5.85],
	[Vector4i(204,184,309,128),Vector2i(211,328),9,"brake",5.80],
	[Vector4i(197,188,306,132),Vector2i(206,327),10,"brake",5.78],
	[Vector4i(196,193,309,132),Vector2i(204,327),11,"brake",5.75],
	[Vector4i(294,255,387,246),Vector2i(314,484),0,"farstop",8.72],
	[Vector4i(298,256,385,249),Vector2i(318,484),1,"farstop",8.72],
	[Vector4i(301,261,383,255),Vector2i(319,484),2,"farstop",8.72],
	[Vector4i(303,260,380,255),Vector2i(315,483),3,"farstop",8.65],
	[Vector4i(292,264,406,202),Vector2i(279,483),4,"farstop",8.56],
	[Vector4i(284,266,414,194),Vector2i(267,483),5,"farstop",8.53],
	[Vector4i(292,265,413,259),Vector2i(291,473),0,"pivot",8.2],
	[Vector4i(245,265,359,279),Vector2i(276,473),1,"lower",8.3],
	[Vector4i(235,267,306,292),Vector2i(263,474),2,"lower",8.3],
	[Vector4i(237,265,280,342),Vector2i(264,474),2,"low",8.3],
	[Vector4i(315,263,328,329),Vector2i(326,563),1,"center",10.25],
	[Vector4i(363,279,336,340),Vector2i(345,578),2,"center",10.25],
	[Vector4i(289,258,242,321),Vector2i(263,484),0,"carry",8.7],
	[Vector4i(267,271,155,323),Vector2i(240,484),1,"carry",8.72],
	[Vector4i(290,262,115,312),Vector2i(270,484),3,"carry",8.85],
	[Vector4i(265,264,64,288),Vector2i(251,484),4,"carry",8.88],

	[Vector4i(213,190,319,183),Vector2i(225,330),0,"up",5.8],
	[Vector4i(211,174,315,158),Vector2i(220,328),1,"up",5.8],
	[Vector4i(210,151,313,142),Vector2i(219,331),2,"up",5.8],
	[Vector4i(207,136,314,132),Vector2i(218,318),3,"up",5.8],
	[Vector4i(213,152,317,143),Vector2i(225,322),4,"up",5.8],
	[Vector4i(213,145,316,136),Vector2i(225,317),5,"up",5.8],
	[Vector4i(212,140,315,134),Vector2i(224,313),6,"up",5.8],
	[Vector4i(214,140,315,131),Vector2i(225,312),7,"up",5.8],
	[Vector4i(213,158,317,147),Vector2i(225,326),8,"up",5.8],
	[Vector4i(212,158,316,145),Vector2i(225,329),9,"up",5.8],
	[Vector4i(212,158,315,148),Vector2i(225,331),10,"up",5.8],
	[Vector4i(213,164,316,150),Vector2i(222,336),11,"up",5.8],
	[Vector4i(231,218,332,211),Vector2i(225,419),0,"land",7.1],
	[Vector4i(228,246,346,242),Vector2i(225,419),1,"land",7.1],
	[Vector4i(231,274,360,270),Vector2i(225,418),2,"land",7.1],
	[Vector4i(234,297,377,284),Vector2i(225,418),3,"land",7.1],
	[Vector4i(218,288,342,258),Vector2i(225,419),4,"land",7.1],
	[Vector4i(218,257,332,208),Vector2i(225,419),5,"land",7.1],
	[Vector4i(219,247,327,174),Vector2i(225,419),6,"land",7.1],
	[Vector4i(220,247,338,167),Vector2i(232,418),7,"land",7.2],
	[Vector4i(200,231,346,163),Vector2i(225,412),0,"rush",7.1],
	[Vector4i(199,253,334,233),Vector2i(214,413),1,"rush",7.1],
	[Vector4i(227,233,337,231),Vector2i(228,413),2,"rush",7.1],
	[Vector4i(266,253,366,255),Vector2i(244,418),3,"rush",7.1],
	[Vector4i(279,256,376,255),Vector2i(252,426),4,"rush",7.1],
	[Vector4i(228,255,339,254),Vector2i(234,414),5,"rush",7.1],
	[Vector4i(208,256,327,241),Vector2i(210,415),6,"rush",7.1],
	[Vector4i(186,253,333,235),Vector2i(213,414),7,"rush",7.15],
	[Vector4i(214,230,329,151),Vector2i(239,403),0,"back",7.1],
	[Vector4i(201,226,292,139),Vector2i(241,403),1,"back",7.1],
	[Vector4i(201,220,268,132),Vector2i(245,394),2,"back",7.1],
	[Vector4i(201,198,281,106),Vector2i(244,390),3,"back",7.1],
	[Vector4i(240,223,315,136),Vector2i(250,420),4,"back",7.1],
	[Vector4i(213,231,305,142),Vector2i(242,419),5,"back",7.1],
	[Vector4i(209,235,311,150),Vector2i(241,419),6,"back",7.1],
	[Vector4i(202,238,311,153),Vector2i(231,420),7,"back",7.1],
	[Vector4i(256,248,347,252),Vector2i(240,425),0,"foot",7.3],
	[Vector4i(230,250,335,252),Vector2i(239,409),1,"foot",7.3],
	[Vector4i(224,252,327,251),Vector2i(236,408),2,"foot",7.3],
	[Vector4i(223,246,332,235),Vector2i(225,410),3,"foot",7.3],
	[Vector4i(273,230,364,145),Vector2i(280,425),4,"foot",7.4],
	[Vector4i(256,238,337,147),Vector2i(270,433),5,"foot",7.4],
	[Vector4i(238,244,325,158),Vector2i(265,427),6,"foot",7.4],
	[Vector4i(234,247,320,159),Vector2i(262,427),7,"foot",7.4],
	[Vector4i(198,180,333,106),Vector2i(219,329),0,"jab",5.80],
	[Vector4i(186,184,330,143),Vector2i(216,327),1,"jab",5.80],
	[Vector4i(172,194,315,189),Vector2i(210,327),2,"jab",5.80],
	[Vector4i(166,205,315,207),Vector2i(206,327),3,"jab",5.80],
	[Vector4i(189,191,340,186),Vector2i(203,296),4,"jab",5.90],
	[Vector4i(190,193,348,184),Vector2i(187,296),5,"jab",5.90],
	[Vector4i(199,194,375,179),Vector2i(173,296),6,"jab",6.00],
	[Vector4i(214,195,405,181),Vector2i(162,296),7,"jab",6.10],
	[Vector4i(215,183,367,165),Vector2i(184,294),8,"jab",6.00],
	[Vector4i(194,182,331,166),Vector2i(200,294),9,"jab",5.90],
	[Vector4i(191,179,323,140),Vector2i(207,294),10,"jab",5.85],
	[Vector4i(190,170,326,114),Vector2i(211,294),11,"jab",5.85],
	[Vector4i(180,182,331,193),Vector2i(214,296),0,"sweep",5.55],
	[Vector4i(175,174,356,147),Vector2i(214,296),1,"sweep",5.55],
	[Vector4i(158,150,358,139),Vector2i(216,296),2,"sweep",5.56],
	[Vector4i(115,141,366,132),Vector2i(222,297),3,"sweep",5.75],
	[Vector4i(196,113,357,141),Vector2i(216,297),4,"sweep",5.70],
	[Vector4i(193,177,356,147),Vector2i(214,297),5,"sweep",5.60],
	[Vector4i(198,183,358,143),Vector2i(215,297),6,"sweep",5.60],
	[Vector4i(199,187,381,141),Vector2i(214,297),7,"sweep",5.63],
	[Vector4i(248,163,383,153),Vector2i(184,293),8,"sweep",5.75],
	[Vector4i(276,163,395,160),Vector2i(186,293),9,"sweep",5.90],
	[Vector4i(215,187,362,157),Vector2i(205,293),10,"sweep",5.80],
	[Vector4i(191,188,332,187),Vector2i(206,293),11,"sweep",5.72],
	[Vector4i(198,167,314,108),Vector2i(220,307),0,"lift",5.60],
	[Vector4i(186,186,326,183),Vector2i(207,306),1,"lift",5.65],
	[Vector4i(183,214,343,239),Vector2i(200,304),2,"lift",5.70],
	[Vector4i(189,242,378,260),Vector2i(193,307),3,"lift",5.70],
	[Vector4i(205,194,355,199),Vector2i(205,294),4,"lift",5.63],
	[Vector4i(208,176,358,136),Vector2i(211,295),5,"lift",5.64],
	[Vector4i(217,163,352,98),Vector2i(211,296),6,"lift",5.64],
	[Vector4i(211,146,334,47),Vector2i(212,296),7,"lift",5.60],
	[Vector4i(216,132,341,23),Vector2i(219,291),8,"lift",5.58],
	[Vector4i(220,138,352,60),Vector2i(219,291),9,"lift",5.58],
	[Vector4i(220,156,346,104),Vector2i(219,291),10,"lift",5.58],
	[Vector4i(212,167,335,124),Vector2i(220,291),11,"lift",5.58],
	[Vector4i(197,175,311,90),Vector2i(217,319),0,"pierce",5.65],
	[Vector4i(190,181,330,147),Vector2i(212,319),1,"pierce",5.65],
	[Vector4i(187,184,336,182),Vector2i(203,319),2,"pierce",5.65],
	[Vector4i(201,197,341,201),Vector2i(196,319),3,"pierce",5.74],
	[Vector4i(213,184,357,182),Vector2i(185,294),4,"pierce",5.80],
	[Vector4i(230,185,372,184),Vector2i(159,293),5,"pierce",5.80],
	[Vector4i(241,189,379,185),Vector2i(134,293),6,"pierce",5.80],
	[Vector4i(271,201,413,193),Vector2i(134,293),7,"pierce",5.80],
	[Vector4i(249,174,381,161),Vector2i(193,291),8,"pierce",5.77],
	[Vector4i(230,180,356,165),Vector2i(200,291),9,"pierce",5.74],
	[Vector4i(202,186,327,155),Vector2i(197,291),10,"pierce",5.74],
	[Vector4i(189,173,309,114),Vector2i(204,292),11,"pierce",5.74],
	[Vector4i(106,160,360,148),Vector2i(218,305),0,"settle",5.82],
	[Vector4i(182,182,359,146),Vector2i(219,305),1,"settle",5.82],
	[Vector4i(208,177,357,146),Vector2i(220,305),2,"settle",5.82],
	[Vector4i(205,177,363,147),Vector2i(221,305),3,"settle",5.82],
	[Vector4i(225,191,378,173),Vector2i(200,286),4,"settle",5.96],
	[Vector4i(225,188,372,157),Vector2i(201,286),5,"settle",5.96],
	[Vector4i(225,183,372,143),Vector2i(201,286),6,"settle",5.96],
	[Vector4i(224,178,373,132),Vector2i(201,286),7,"settle",5.96],
	[Vector4i(220,203,363,149),Vector2i(193,292),8,"settle",5.92],
	[Vector4i(214,188,354,123),Vector2i(195,292),9,"settle",5.92],
	[Vector4i(210,177,357,106),Vector2i(201,292),10,"settle",5.92],
	[Vector4i(210,170,356,103),Vector2i(215,292),11,"settle",5.92],
	[Vector4i(190,238,345,223),Vector2i(183,391),0,"stridep",6.10],
	[Vector4i(180,218,350,207),Vector2i(185,391),1,"stridep",6.16],
	[Vector4i(190,213,357,211),Vector2i(194,392),2,"stridep",6.25],
	[Vector4i(230,236,397,229),Vector2i(178,389),3,"stridep",6.25],
	[Vector4i(249,228,418,223),Vector2i(203,373),4,"stridep",6.28],
	[Vector4i(256,233,422,227),Vector2i(192,373),5,"stridep",6.28],
	[Vector4i(239,241,406,233),Vector2i(186,373),6,"stridep",6.28],
	[Vector4i(245,249,408,238),Vector2i(182,374),7,"stridep",6.28],
	[Vector4i(234,237,320,227),Vector2i(269,418),0,"heel",7.37],
	[Vector4i(232,236,318,229),Vector2i(261,418),1,"heel",7.31],
	[Vector4i(233,234,320,230),Vector2i(255,418),2,"heel",7.25],
	[Vector4i(233,235,329,233),Vector2i(246,418),3,"heel",7.20],
	[Vector4i(250,289,397,215),Vector2i(260,436),4,"reset20",7.16],
	[Vector4i(252,287,384,206),Vector2i(260,436),5,"reset20",7.22],
	[Vector4i(247,275,383,192),Vector2i(260,436),6,"reset20",7.44],
	[Vector4i(228,239,332,157),Vector2i(232,416),7,"heel",7.89],
	[Vector4i(194,197,307,139),Vector2i(208,324),0,"raise",5.56],
	[Vector4i(194,192,299,127),Vector2i(208,324),1,"raise",5.56],
	[Vector4i(193,187,298,117),Vector2i(208,324),2,"raise",5.56],
	[Vector4i(193,183,295,104),Vector2i(208,324),3,"raise",5.56],
	[Vector4i(193,181,295,101),Vector2i(208,324),4,"raise",5.56],
	[Vector4i(195,185,296,101),Vector2i(208,324),5,"raise",5.56],
	[Vector4i(194,185,296,101),Vector2i(208,324),6,"raise",5.56],
	[Vector4i(193,188,296,103),Vector2i(208,324),7,"raise",5.56],
	[Vector4i(194,198,298,117),Vector2i(208,325),8,"raise",5.56],
	[Vector4i(196,200,297,129),Vector2i(208,325),9,"raise",5.56],
	[Vector4i(193,204,302,142),Vector2i(208,325),10,"raise",5.56],
	[Vector4i(193,207,303,146),Vector2i(208,325),11,"raise",5.56],
	[Vector4i(227,228,354,132),Vector2i(240,401),0,"recoil",6.225],
	[Vector4i(237,240,340,165),Vector2i(240,401),1,"recoil",6.225],
	[Vector4i(240,259,327,204),Vector2i(240,401),2,"recoil",6.225],
	[Vector4i(251,268,326,224),Vector2i(241,401),3,"recoil",6.225],
	[Vector4i(242,255,330,198),Vector2i(239,402),4,"recoil",6.225],
	[Vector4i(238,230,341,157),Vector2i(239,402),5,"recoil",6.225],
	[Vector4i(238,217,344,139),Vector2i(241,402),6,"recoil",6.225],
	[Vector4i(227,221,349,126),Vector2i(240,402),7,"recoil",6.225],
]
static func bank(n:int)->int:
	if n<12:return 0
	if n>=195:return 17
	if n>=183:return 16
	if n>=175:return 15
	if n>=107:return 9+(n-107)/12
	if n>=99:return 8
	if n>=83:return 7
	if n>=75:return 6
	if n>=63:return 5
	if n in [12,21]:return 2
	if n>=35:return 3 if n<47 else 4
	if n in [20,29] or n>=30:return 2
	return 1
static func size_of(n:int)->Vector2i:
	if n>=175:return Vector2i(496,448)
	if n>=107:return Vector2i(512,352)
	if n>=75:return Vector2i(496,448)
	return Vector2i(576,512) if bank(n) in [2,4] else SIZE
static func foot(n:int)->Vector2i:
	if n>=175:return Vector2i(260,436)
	if n>=107:return Vector2i(208,340)
	if n>=75:return Vector2i(260,436)
	return Vector2i(300,490) if bank(n) in [2,4] else FOOT
static func coord(n:int)->int:
	if n>=195:return n-195
	if n>=183:return n-183
	if n>=175:return n-175
	if n>=107:return (n-107)%12
	if n>=99:return n-99
	if n>=83:return n-83
	if n>=75:return n-75
	if n>=63:return n-63
	if n==12:return 7
	if n==21:return 8
	if n>=47:return n-47
	if n>=35:return n-35
	if n==20:return 0
	if n==29:return 1
	if n>=30:return n-28
	if n>20:return n-13
	return n if n<12 else n-12
static func base(n:int)->Vector2i:
	if n<12:return Vector2i(210,IDLE_BASE[n])
	return RUN[n-12][1]
static func ratio(n:int)->float:
	return 5.5 if n<12 else RUN[n-12][4]*packing(n)
static func packing(n:int)->float:
	return .8 if n in [57,58] else 1.
static func grip(n:int,far:=false)->Vector2:
	var g:Vector4i=IDLE[n] if n<12 else RUN[n-12][0]
	var hand:=Vector2i(g.z,g.w) if far else Vector2i(g.x,g.y)
	return Vector2(hand-base(n))*packing(n)/ratio(n)
static func source(n:int)->Rect2:
	var t:=coord(n)
	return Rect2(Vector2i(t%4,t/4)*size_of(n),size_of(n))
static func dest(n:int)->Rect2:
	return Rect2(-Vector2(foot(n))/ratio(n),Vector2(size_of(n))/ratio(n))