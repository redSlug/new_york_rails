class_name NycFacts
extends RefCounted
## The fact on the game-over screen: something to learn about New York, and one thing to go do about it.
## Each entry: [headline, one-line detail, "go" line, Wikipedia page, Wikipedia page title shown to the player].
## Every entry was checked against its Wikipedia page. The go lines work from anywhere.

const WIKI := "https://en.wikipedia.org/wiki/"

const FACTS := [
	["The subway opened in 1904.", "A ride cost five cents.",
		"On your next New York trip, ride the subway once and look for the old tile in the stations.", "New_York_City_Subway", "New York City Subway"],
	["The subway has 472 stations. Or 423.", "The MTA counts 472, but if you count each station where lines connect as one, it's 423.",
		"Wherever you are, pick a train or bus stop you've never used and get off there.", "New_York_City_Subway", "New York City Subway"],
	["The subway has over 665 miles of track.", "That's the track trains carry passengers on.",
		"Visiting New York? Ride a line to the very end and see what's there.", "New_York_City_Subway", "New York City Subway"],
	["The deepest station is about 180 feet down.", "191 St on the 1 train is the deepest. Riders reach the platform by elevator.",
		"Visiting? Take the elevator down at 191 St and walk the long tunnel.", "191st_Street_station", "191st Street station"],
	["The highest station is 87.5 feet up.", "Smith–9th Sts in Brooklyn was built tall so ships with tall masts could pass under it on the Gowanus Canal.",
		"On a Brooklyn trip, ride the F or G there for a view of the city from the platform.", "Smith–Ninth_Streets_station", "Smith–Ninth Streets station"],
	["One train ride can last about 31 miles.", "The A train runs from Inwood to Far Rockaway without a transfer.",
		"Visiting New York? Take the A to the Rockaways and end the day at the beach.", "A_(New_York_City_Subway_service)", "A (New York City Subway service)"],
	["The MetroCard is retired.", "Sales ended on December 31, 2025, and tap-to-pay (OMNY) took over.",
		"If you're in New York, tap your phone or card at the gate like a local.", "MetroCard", "MetroCard"],
	["The Second Avenue Subway took almost a century.", "It was planned in the 1920s and first opened on January 1, 2017.",
		"Ask an older relative what's taken them decades to finish.", "Second_Avenue_Subway", "Second Avenue Subway"],
	["The 7 train got a brand-new stop in 2015.", "It reaches Hudson Yards, on the far west side of Manhattan.",
		"Visiting? Ride to Hudson Yards and walk the High Line downtown.", "34th_Street–Hudson_Yards_station", "34th Street–Hudson Yards station"],
	["There's a subway station you can't ride to.", "The City Hall station closed in 1945, but it still has curved tile ceilings and brass chandeliers.",
		"Next time you're in New York, ask the Transit Museum about tours.", "City_Hall_(IRT_Lexington_Avenue_Line)", "City Hall station"],
	["A museum lives inside a real subway station.", "The New York Transit Museum is in a retired Brooklyn station, with vintage subway cars on the platform.",
		"Visiting? Go sit in a vintage subway car there.", "New_York_Transit_Museum", "New York Transit Museum"],
	["The last Bronx El train ran in 1973.", "The Third Avenue El was an elevated train that ran above the street.",
		"On a trip, ride the elevated 7 in Queens and look out the window.", "IRT_Third_Avenue_Line", "IRT Third Avenue Line"],
	["Grand Central has 44 platforms.", "That's more than any other railroad station in the world.",
		"Visiting New York? Stand on the main floor and watch people for five minutes.", "Grand_Central_Terminal", "Grand Central Terminal"],
	["Grand Central has a whispering corner.", "Outside the Oyster Bar, a whisper into one corner of the arch carries across to someone standing in the opposite corner.",
		"Bring a friend, stand in opposite corners and whisper something silly.", "Grand_Central_Terminal", "Grand Central Terminal"],
	["A secret platform sits under a fancy hotel.", "Track 61, beneath the Waldorf Astoria, was used by President Franklin D. Roosevelt.",
		"Visiting? Walk Grand Central's lower level and imagine the hidden platform.", "Track_61_(New_York_City)", "Track 61"],
	["The original Penn Station was torn down in 1963.", "Madison Square Garden now sits above the station that replaced it.",
		"On a New York trip, visit Moynihan Train Hall across the street.", "Penn_Station_(1910-1963)", "Pennsylvania Station (1910–1963)"],
	["The Long Island Rail Road is the oldest in the US.", "It still runs under the name and charter it got in 1834.",
		"Visiting? Take a train out of the city to the beach or the North Fork.", "Long_Island_Rail_Road", "Long Island Rail Road"],
	["A secret subway ran under Broadway in 1870.", "It was a short train pushed by air, built quietly by Alfred Ely Beach.",
		"Next time you're in lower Manhattan, walk Broadway by City Hall and imagine it.", "Beach_Pneumatic_Transit", "Beach Pneumatic Transit"],
	["New York has a commuter cable car.", "The Roosevelt Island Tram, from 1976, was the first of its kind in North America.",
		"Visiting New York? Ride it.", "Roosevelt_Island_Tramway", "Roosevelt Island Tramway"],
	["A boat ride past the Statue of Liberty is free.", "The Staten Island Ferry has cost nothing since 1997.",
		"Planning a trip? Ride it free and wave at the Statue of Liberty.", "Staten_Island_Ferry", "Staten Island Ferry"],
	["The George Washington Bridge is the world's busiest motor vehicle bridge.", "It carries over 100 million vehicles a year, on 14 lanes.",
		"Visiting? Walk across it on the pedestrian path.", "George_Washington_Bridge", "George Washington Bridge"],
	["The Holland Tunnel is named for an engineer who never saw it open.", "Clifford Holland died in 1924, three years before the tunnel opened.",
		"Ask someone who a street or bridge near you is named after.", "Clifford_Milburn_Holland", "Clifford Milburn Holland"],
	["A famous bridge was misspelled for decades.", "The Verrazzano-Narrows Bridge was missing a z in its name until New York fixed it in 2018.",
		"Look up the spelling of a landmark near you.", "Verrazzano–Narrows_Bridge", "Verrazzano–Narrows Bridge"],
	["21 elephants once walked across the Brooklyn Bridge.", "P.T. Barnum's parade in 1884 showed a worried city that the bridge was safe.",
		"Visiting? Walk the Brooklyn Bridge at sunset.", "Brooklyn_Bridge", "Brooklyn Bridge"],
	["New York had electric taxis in 1897.", "The Electrobat cabs ran on batteries, long before today's electric cars.",
		"On a trip, take a yellow cab and ask the driver for their weirdest ride.", "Electrobat", "Electrobat"],
	["The first New York Pride march was in 1970.", "It marked the first anniversary of Stonewall and walked 51 blocks to Central Park.",
		"Visit the Stonewall Inn on a New York trip, or go to a Pride event near you.", "NYC_Pride_March", "NYC Pride March"],
	["The first Macy's parade had real zoo animals.", "In 1924 the animals came from the Central Park Zoo. Balloons took over a few years later.",
		"Visit the Central Park Zoo, or any zoo near you.", "Macy's_Thanksgiving_Day_Parade", "Macy's Thanksgiving Day Parade"],
	["The Empire State Building went up in about 410 days.", "That's a little over a year from start to finish.",
		"Visiting? Go to the top.", "Empire_State_Building", "Empire State Building"],
	["Lombardi's is credited as the first US pizzeria.", "It opened in 1905, though some historians say others came earlier.",
		"Get a slice. Fold it. On a New York trip, try Lombardi's.", "Lombardi's_Pizza", "Lombardi's Pizza"],
	["The Times Square ball first dropped in 1907.", "It has dropped every year since, except 1942 and 1943, because of wartime blackouts.",
		"Visiting New York? Stand in Times Square for a minute, then leave.", "Times_Square_Ball", "Times Square Ball"],
	["The mayor read the comics on the radio.", "During a newspaper strike in July 1945, Mayor La Guardia read the comics aloud over the radio.",
		"Read a comic aloud to someone, doing all the voices.", "Fiorello_La_Guardia", "Fiorello La Guardia"],
	["73 million people watched the Beatles in New York.", "They played the Ed Sullivan Show on February 9, 1964.",
		"Put on a Beatles song and dance for one minute.", "The_Beatles_on_The_Ed_Sullivan_Show", "The Beatles on The Ed Sullivan Show"],
	["Coney Island has a Mermaid Parade.", "It has marched every June since 1983.",
		"Plan a June trip to Coney Island and bring glitter.", "Coney_Island_Mermaid_Parade", "Coney Island Mermaid Parade"],
	["The Cyclone roller coaster is from 1927.", "It opened on June 26, 1927, at Coney Island and still runs.",
		"Visiting? Ride it. Keep your hands up.", "Coney_Island_Cyclone", "Coney Island Cyclone"],
	["The famous hot dog contest might be a publicity stunt.", "The story that it began in 1916 is disputed, and a publicist said he helped make up the origin story.",
		"Eat a hot dog outside. In New York, try one at Coney Island.", "Nathan's_Hot_Dog_Eating_Contest", "Nathan's Hot Dog Eating Contest"],
	["The Statue of Liberty was a gift from France.", "It was dedicated in 1886, on a rainy, foggy day.",
		"Visiting? Take the ferry to see her up close.", "Statue_of_Liberty", "Statue of Liberty"],
	["The Mets lost 120 games, then won the World Series.", "They lost 120 in their first season, 1962, and were champions seven years later, in 1969.",
		"Go to a ballgame and cheer for the underdog.", "History_of_the_New_York_Mets", "History of the New York Mets"],
	["The Dodgers are named after trolleys.", "Brooklyn residents had a reputation for dodging streetcars, so the team became the Trolley Dodgers.",
		"Cross the street with your head up and look both ways.", "Brooklyn_Dodgers", "Brooklyn Dodgers"],
	["A pastry once had people lining up before dawn.", "The Cronut launched at a SoHo bakery in May 2013.",
		"Try one new pastry today.", "Cronut", "Cronut"],
	["A rat dragging pizza went viral.", "In 2015, a video of a rat hauling a slice down subway stairs at First Avenue made the rounds online.",
		"Take a photo of the silliest thing you see on your commute.", "Pizza_Rat", "Pizza Rat"],
	["New Yorkers have shared bikes since 2013.", "Citi Bike launched that year.",
		"Visiting? Rent a bike and ride the Hudson River Greenway.", "Citi_Bike", "Citi Bike"],
	["Manhattan's grid was planned in 1811.", "The Commissioners' Plan laid out the streets from Houston Street up to 155th Street.",
		"On a New York trip, walk ten blocks up an avenue.", "Commissioners'_Plan_of_1811", "Commissioners' Plan of 1811"],
	["The 1972 subway map is a design icon.", "Massimo Vignelli's map was replaced by a more geographic one by 1979.",
		"Look at a transit map near you and see if you can improve it.", "New_York_City_Subway_map", "New York City Subway map"],
	["A giant steel globe is left over from a World's Fair.", "The 140-foot Unisphere was built for the 1964 New York World's Fair and is still in Queens.",
		"Visiting? Go see the giant globe in Flushing Meadows Park.", "Unisphere", "Unisphere"],
	["The Rockefeller tree tradition started with workers.", "In 1931, construction workers put up a small tree at Rockefeller Center.",
		"Visit the tree in December, or put up lights at home.", "Rockefeller_Center_Christmas_Tree", "Rockefeller Center Christmas Tree"],
	["An egg cream has no egg and no cream.", "It's made of milk, seltzer and chocolate or vanilla syrup.",
		"Order one at a diner on a New York trip and tell everyone.", "Egg_cream", "Egg cream"],
	["Sheep grazed in Central Park until 1934.", "The sheep were moved out that year, but the lawn kept the name Sheep Meadow.",
		"Lie down on the grass in a park for ten minutes.", "Sheep_Meadow", "Sheep Meadow"],
	["The Brooklyn Bridge had wine cellars inside.", "The vaults at the ends of the bridge were designed as wine cellars and rented to local businesses.",
		"Visiting? Walk to DUMBO and enjoy the view from underneath.", "Brooklyn_Bridge", "Brooklyn Bridge"],
]


## A fact for this game, never the same one twice in a row. `rng` is only for tests.
static func pick(rng: RandomNumberGenerator = null) -> Dictionary:
	var last := HighScore.last_fact()
	var i := last
	while i == last:
		i = rng.randi_range(0, FACTS.size() - 1) if rng != null else randi_range(0, FACTS.size() - 1)
	HighScore.save_last_fact(i)
	return entry(i)


static func entry(i: int) -> Dictionary:
	var f: Array = FACTS[i]
	return {"index": i, "headline": f[0], "detail": f[1], "go": f[2], "url": WIKI + f[3], "page": f[4]}
