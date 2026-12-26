extends RefCounted

# A phone-sized NYC Subway board: 29 of the big stops joined by straight track, on a diagram rather than the
# real geography. Uptown is to the right, as on the full board (core/subway_board.gd).

const CITIES := {
	"Bay Ridge-95 St": Vector2(80, 110), "Coney Island": Vector2(70, 380),
	"Brighton Beach": Vector2(70, 540), "Kings Hwy": Vector2(210, 460),
	"Flatbush Av": Vector2(230, 660), "Church Av": Vector2(320, 340),
	"Prospect Park": Vector2(360, 510), "Atlantic Av": Vector2(330, 180),
	"Franklin Av": Vector2(480, 420), "Broadway Junction": Vector2(500, 640),
	"Borough Hall": Vector2(460, 240), "Jay St": Vector2(420, 70),
	"South Ferry": Vector2(560, 90), "World Trade Center": Vector2(700, 70),
	"Canal St": Vector2(610, 250), "Lorimer St": Vector2(650, 540),
	"W 4 St": Vector2(770, 160), "Union Sq": Vector2(720, 340),
	"Herald Sq": Vector2(880, 270), "Times Sq": Vector2(960, 130),
	"Grand Central": Vector2(850, 410), "Court Sq": Vector2(800, 550),
	"Jackson Hts": Vector2(960, 620), "Lex Av/59 St": Vector2(990, 380),
	"Columbus Circle": Vector2(1080, 230), "96 St": Vector2(1130, 420),
	"168 St": Vector2(1190, 80), "Yankee Stadium": Vector2(1230, 290),
	"Woodlawn": Vector2(1320, 160),
}

# [from, to, card color, lines]. Lengths come from the distance on the diagram. Gray takes any one color.
const ROUTES := [
	["Bay Ridge-95 St", "Jay St", "yellow", "R"],
	["Bay Ridge-95 St", "Coney Island", "gray", ""], ["Coney Island", "Brighton Beach", "yellow", "Q"],
	["Coney Island", "Kings Hwy", "orange", "F"], ["Coney Island", "Church Av", "orange", "F"],
	["Brighton Beach", "Kings Hwy", "yellow", "B Q"], ["Brighton Beach", "Flatbush Av", "gray", ""],
	["Kings Hwy", "Church Av", "orange", "F"], ["Kings Hwy", "Prospect Park", "yellow", "B Q"],
	["Kings Hwy", "Flatbush Av", "gray", ""], ["Flatbush Av", "Prospect Park", "red", "2 5"],
	["Flatbush Av", "Broadway Junction", "gray", ""], ["Church Av", "Prospect Park", "yellow", "B Q"],
	["Church Av", "Atlantic Av", "orange", "F G"], ["Church Av", "Franklin Av", "gray", "S"],
	["Prospect Park", "Franklin Av", "gray", "S"], ["Prospect Park", "Broadway Junction", "green", "3 4"],
	["Atlantic Av", "Jay St", "yellow", "N R"], ["Atlantic Av", "Borough Hall", "red", "2 3"],
	["Jay St", "Borough Hall", "blue", "A C"],
	["Jay St", "South Ferry", "yellow", "R W"], ["Borough Hall", "South Ferry", "green", "4 5"],
	["Borough Hall", "Canal St", "red", "2 3"], ["Borough Hall", "Franklin Av", "blue", "A C"],
	["Franklin Av", "Broadway Junction", "blue", "A C"], ["Franklin Av", "Lorimer St", "gray", "G"],
	["Broadway Junction", "Lorimer St", "gray", "L"],
	["Lorimer St", "Union Sq", "gray", "L"], ["Lorimer St", "Court Sq", "gray", "G"],
	["South Ferry", "World Trade Center", "red", "1"], ["South Ferry", "Canal St", "gray", ""],
	["World Trade Center", "W 4 St", "blue", "A C E"],
	["Canal St", "W 4 St", "blue", "A C E"],
	["Canal St", "Union Sq", "green", "4 6"], ["W 4 St", "Union Sq", "gray", "L"],
	["W 4 St", "Herald Sq", "orange", "B D F M"], ["W 4 St", "Times Sq", "red", "1 2"],
	["Union Sq", "Herald Sq", "yellow", "N Q R W"], ["Union Sq", "Grand Central", "green", "4 6"],
	["Herald Sq", "Times Sq", "yellow", "N Q R W"], ["Herald Sq", "Grand Central", "purple", "7"],
	["Herald Sq", "Lex Av/59 St", "orange", "F"], ["Herald Sq", "Columbus Circle", "orange", "B D"],
	["Times Sq", "Columbus Circle", "red", "1"], ["Times Sq", "168 St", "blue", "A C"],
	["Grand Central", "Lex Av/59 St", "green", "4 6"], ["Grand Central", "Court Sq", "purple", "7"],
	["Court Sq", "Jackson Hts", "purple", "7"],
	["Jackson Hts", "Lex Av/59 St", "yellow", "R"],
	["Lex Av/59 St", "Columbus Circle", "yellow", "N R W"], ["Lex Av/59 St", "96 St", "yellow", "Q"],
	["Columbus Circle", "96 St", "gray", ""], ["Columbus Circle", "168 St", "blue", "A C"],
	["Columbus Circle", "Yankee Stadium", "orange", "B D"], ["96 St", "Yankee Stadium", "green", "4"],
	["168 St", "Yankee Stadium", "orange", "D"], ["168 St", "Woodlawn", "gray", ""],
	["Yankee Stadium", "Woodlawn", "green", "4"],
]

const TICKETS := [
	["Bay Ridge-95 St", "Union Sq"], ["Bay Ridge-95 St", "Times Sq"], ["Bay Ridge-95 St", "Lorimer St"],
	["Coney Island", "Canal St"], ["Coney Island", "Herald Sq"], ["Coney Island", "Court Sq"],
	["Coney Island", "Union Sq"], ["Brighton Beach", "W 4 St"], ["Brighton Beach", "Lorimer St"],
	["Kings Hwy", "World Trade Center"], ["Kings Hwy", "Grand Central"], ["Flatbush Av", "Times Sq"],
	["Flatbush Av", "Canal St"], ["Flatbush Av", "Jay St"], ["Church Av", "Grand Central"],
	["Church Av", "Times Sq"], ["Prospect Park", "Herald Sq"], ["Atlantic Av", "Columbus Circle"],
	["Atlantic Av", "Lex Av/59 St"], ["Jay St", "Jackson Hts"], ["Borough Hall", "96 St"],
	["Franklin Av", "Times Sq"], ["Broadway Junction", "Herald Sq"], ["Broadway Junction", "Columbus Circle"],
	["Broadway Junction", "World Trade Center"], ["South Ferry", "Columbus Circle"], ["South Ferry", "Jackson Hts"],
	["World Trade Center", "Yankee Stadium"], ["World Trade Center", "Jackson Hts"], ["Canal St", "168 St"],
	["Lorimer St", "Columbus Circle"], ["Lorimer St", "Woodlawn"], ["Union Sq", "Woodlawn"],
	["Union Sq", "168 St"], ["W 4 St", "Yankee Stadium"], ["Court Sq", "168 St"],
	["Grand Central", "Woodlawn"], ["Jackson Hts", "168 St"], ["Herald Sq", "Woodlawn"],
	["Times Sq", "Jackson Hts"], ["Church Av", "Canal St"], ["Franklin Av", "W 4 St"],
]

const SHORT_NAMES := {
	"Bay Ridge-95 St": "Bay Ridge", "World Trade Center": "WTC", "Broadway Junction": "Broadway Jct",
	"Yankee Stadium": "Yankee Stad.", "Columbus Circle": "Columbus Cir", "Brighton Beach": "Brighton Bch",
}
