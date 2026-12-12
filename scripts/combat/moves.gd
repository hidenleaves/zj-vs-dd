extends RefCounted

# Frames are one-based. A zero link ends a chain.
const TABLE := {
	1: {start=4, active=3, end=18, damage=6, stun=14, push=3, reach=49, link=2, pause=3},
	2: {start=5, active=3, end=21, damage=8, stun=16, push=4, reach=57, link=3, pause=4},
	3: {start=7, active=4, end=31, damage=12, stun=20, push=36, reach=66, link=0, pause=6},
	4: {start=10, active=5, end=39, damage=18, stun=23, push=50, reach=99, link=0, pause=7}
}
