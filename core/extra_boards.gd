extends RefCounted

# Manhattan runs from downtown on the left to uptown on the right, with
# west-side, central, and east-side corridors connected by crosstown links.
const MANHATTAN_CITIES := {
	"Tribeca": Vector2(80, 175), "West Village": Vector2(220, 160),
	"Chelsea": Vector2(365, 165), "Hudson Yards": Vector2(510, 150),
	"Hell's Kitchen": Vector2(655, 165), "Upper West Side": Vector2(800, 150),
	"Morningside Heights": Vector2(945, 165), "Washington Heights": Vector2(1090, 150),
	"Financial District": Vector2(75, 365), "SoHo": Vector2(200, 345),
	"Greenwich Village": Vector2(335, 355), "Flatiron": Vector2(470, 340),
	"Times Square": Vector2(605, 355), "Columbus Circle": Vector2(740, 340),
	"Central Park": Vector2(875, 355), "Harlem": Vector2(1010, 340),
	"Inwood": Vector2(1145, 355), "Fort George": Vector2(1155, 245),
	"Two Bridges": Vector2(45, 626), "Chinatown": Vector2(135, 540),
	"Lower East Side": Vector2(275, 540), "East Village": Vector2(415, 545),
	"Gramercy": Vector2(555, 535), "Murray Hill": Vector2(695, 545),
	"Midtown East": Vector2(835, 535), "Upper East Side": Vector2(975, 545),
	"East Harlem": Vector2(1115, 535), "Kips Bay": Vector2(655, 638),
	"Yorkville": Vector2(1000, 665),
}

const MANHATTAN_TICKETS := [
	["Tribeca", "Hudson Yards"], ["Tribeca", "Times Square"],
	["Tribeca", "East Village"], ["Tribeca", "Murray Hill"],
	["West Village", "Hell's Kitchen"], ["West Village", "Columbus Circle"],
	["West Village", "Gramercy"], ["West Village", "Midtown East"],
	["Chelsea", "Morningside Heights"], ["Chelsea", "Central Park"],
	["Chelsea", "Upper East Side"], ["Chelsea", "East Harlem"],
	["Hudson Yards", "Morningside Heights"], ["Hudson Yards", "Inwood"],
	["Hell's Kitchen", "Inwood"], ["Hell's Kitchen", "East Harlem"],
	["Upper West Side", "East Harlem"], ["Upper West Side", "Washington Heights"],
	["Morningside Heights", "Inwood"], ["Washington Heights", "East Harlem"],
	["Fort George", "Upper East Side"], ["Fort George", "Central Park"],
	["Financial District", "Flatiron"], ["Financial District", "Columbus Circle"],
	["Financial District", "Gramercy"], ["SoHo", "Columbus Circle"],
	["SoHo", "Murray Hill"], ["Greenwich Village", "Upper West Side"],
	["Greenwich Village", "Midtown East"], ["Flatiron", "Harlem"],
	["Flatiron", "Upper East Side"], ["Times Square", "Lower East Side"],
	["Times Square", "East Harlem"], ["Columbus Circle", "Washington Heights"],
	["Central Park", "Inwood"], ["Harlem", "Gramercy"],
	["Chinatown", "Chelsea"], ["Two Bridges", "West Village"], ["Two Bridges", "Flatiron"],
	["Chinatown", "Gramercy"], ["Lower East Side", "Hudson Yards"],
	["Lower East Side", "Murray Hill"], ["East Village", "Upper East Side"],
	["Gramercy", "Upper East Side"], ["Murray Hill", "Inwood"],
	["Kips Bay", "Columbus Circle"], ["Yorkville", "Flatiron"],
]

const MANHATTAN_SHORT_NAMES := {
	"Washington Heights": "Wash. Hts.", "Morningside Heights": "Morningside",
	"Financial District": "FiDi", "Greenwich Village": "Greenwich Vlg.",
	"Upper West Side": "Upper West", "Upper East Side": "Upper East",
	"Lower East Side": "Lower East", "Columbus Circle": "Columbus Cir.",
}

# A state schematic, with routes through the Southern Tier, the Erie corridor,
# the North Country, and the Hudson Valley. Town positions are diagrammatic.
const STATE_CITIES := {
	"Niagara Falls": Vector2(85, 250), "Buffalo": Vector2(100, 400),
	"Jamestown": Vector2(90, 565), "Dunkirk": Vector2(85, 480),
	"Batavia": Vector2(225, 365), "Rochester": Vector2(355, 265),
	"Geneseo": Vector2(350, 425), "Olean": Vector2(250, 580),
	"Hornell": Vector2(390, 575), "Canandaigua": Vector2(482, 349),
	"Geneva": Vector2(543, 425), "Penn Yan": Vector2(500, 504),
	"Elmira": Vector2(525, 600), "Oswego": Vector2(590, 215),
	"Auburn": Vector2(643, 355), "Ithaca": Vector2(643, 507),
	"Watertown": Vector2(724, 105), "Syracuse": Vector2(755, 290),
	"Cortland": Vector2(744, 440), "Binghamton": Vector2(765, 605),
	"Rome": Vector2(855, 225), "Utica": Vector2(929, 308),
	"Old Forge": Vector2(870, 110), "Potsdam": Vector2(1005, 60),
	"Saranac Lake": Vector2(1030, 168), "Plattsburgh": Vector2(1140, 82),
	"Ticonderoga": Vector2(1150, 222), "Glens Falls": Vector2(1115, 323),
	"Oneonta": Vector2(915, 454), "Cooperstown": Vector2(1000, 396),
	"Albany": Vector2(1090, 445), "Catskill": Vector2(1000, 546),
	"Kingston": Vector2(1040, 620), "Poughkeepsie": Vector2(1150, 549),
	"Newburgh": Vector2(1090, 705), "New York City": Vector2(1160, 720),
	"Hicksville": Vector2(1280, 720), "Riverhead": Vector2(1400, 650),
}

const STATE_TICKETS := [
	["Niagara Falls", "Rochester"], ["Niagara Falls", "Geneseo"],
	["Niagara Falls", "Olean"], ["Niagara Falls", "Geneva"],
	["Buffalo", "Canandaigua"], ["Buffalo", "Hornell"],
	["Buffalo", "Penn Yan"], ["Buffalo", "Oswego"],
	["Dunkirk", "Geneseo"], ["Dunkirk", "Geneva"],
	["Jamestown", "Hornell"], ["Jamestown", "Elmira"], ["Jamestown", "Rochester"],
	["Batavia", "Elmira"], ["Batavia", "Auburn"],
	["Rochester", "Syracuse"], ["Rochester", "Ithaca"], ["Rochester", "Watertown"],
	["Geneseo", "Oswego"], ["Olean", "Ithaca"], ["Hornell", "Auburn"],
	["Canandaigua", "Cortland"], ["Geneva", "Binghamton"],
	["Penn Yan", "Rome"], ["Elmira", "Syracuse"], ["Oswego", "Utica"],
	["Oswego", "Potsdam"], ["Auburn", "Old Forge"], ["Ithaca", "Utica"],
	["Ithaca", "Oneonta"], ["Watertown", "Saranac Lake"], ["Watertown", "Utica"],
	["Syracuse", "Albany"], ["Syracuse", "Glens Falls"], ["Cortland", "Cooperstown"],
	["Binghamton", "Albany"], ["Binghamton", "Kingston"],
	["Rome", "Ticonderoga"], ["Utica", "Glens Falls"], ["Utica", "Catskill"],
	["Old Forge", "Glens Falls"], ["Potsdam", "Ticonderoga"], ["Potsdam", "Glens Falls"],
	["Plattsburgh", "Albany"], ["Plattsburgh", "Cooperstown"],
	["Saranac Lake", "Catskill"], ["Ticonderoga", "Poughkeepsie"],
	["Glens Falls", "Newburgh"], ["Oneonta", "Poughkeepsie"],
	["Oneonta", "New York City"], ["Cooperstown", "Newburgh"],
	["Albany", "New York City"], ["Catskill", "New York City"],
	["New York City", "Plattsburgh"], ["Buffalo", "Albany"],
	["Hicksville", "Poughkeepsie"], ["Riverhead", "Newburgh"], ["Riverhead", "Kingston"],
]

const STATE_SHORT_NAMES := {
	"New York City": "NYC", "Saranac Lake": "Saranac Lk.",
	"Poughkeepsie": "Poughk.",
}
