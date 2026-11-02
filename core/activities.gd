class_name Activities
extends RefCounted
## Things to do after a game, shown on the game-over screen. Each reads after "Try ".
## Copied from the antiAddictionMessages list in the tiles project.

const LIST := [
	"messaging a friend",
	"drinking some water",
	"writing some gratitudes",
	"checking in on someone",
	"writing some self affirmations",
	"looking at pictures",
	"doing some exercises",
	"doing some stretches",
	"listening to a podcast",
	"dancing",
	"smiling in the mirror",
	"doing something creative",
	"writing yourself a love letter",
	"starting to envision your next vacation",
	"looking or going outside",
	"studying a new language",
	"making plans with a friend",
	"writing a letter to a friend",
	"sending love to someone you care about",
	"planning your next outdoor adventure",
	"making some art",
	"writing a poem",
	"reading a book or listening to an audiobook",
	"listening to music",
	"making a plan to host a game night",
	"observing three things in your physical space",
	"writing a letter to your future self",
	"signing up for a 5K race or a physical fitness challenge",
	"taking a few deep, mindful breaths",
	"watching a short documentary on a random topic",
	"organizing your phone apps or digital files",
	"setting a small, achievable goal for the next hour",
	"taking yourself on a small, solo \"date\"",
]


static func pick() -> String:
	return LIST[randi() % LIST.size()]
