class_name Levels
## Level data. Boxes are [centre x, TOP y, centre z, width, height, depth].
## A mover also has `to` (its x, top y, z when open) and the plates it needs.

const ALL: Array[Dictionary] = [
	{
		name = "UNO", echoes = 0, spawn = Vector3(-15, 0, 0), exit = Vector3(12.5, 0, 0),
		text = "TOCCA DOVE\nVUOI ANDARE",
		boxes = [[-12, 0, 0, 12, 14, 7], [8, 0, 0, 14, 9, 7]],
		plates = [{at = Vector3(-8, 0, 0), latch = true}],
		movers = [{box = [-2.5, 0, -15, 6.9, 6, 5], to = Vector3(-2.5, 0, 0), plates = [0]}],
		solution = [["go", 12.5, 0, 0, 0.0], ["go", -8, 0, 0, 3.8], ["go", 12.5, 0, 0, 0.0]],
	},
	{
		name = "DUE", echoes = 1, spawn = Vector3(-5, 0, 0), exit = Vector3(15.5, 0, 0),
		text = "RESTA SULLA LASTRA\nPOI SDOPPIATI",
		boxes = [[-8, 0, 0, 16, 12, 9], [12, 0, 0, 12, 16, 8]],
		plates = [{at = Vector3(-13, 0, 1)}],
		movers = [{box = [3, -9, 0, 5.9, 8, 5], to = Vector3(3, 0, 0), plates = [0]}],
		solution = [["go", -13, 0, 1, 0.5], ["split"], ["go", -1.5, 0, 0, 3.5], ["go", 15.5, 0, 0, 0.0]],
	},
	{
		name = "TRE", echoes = 2, spawn = Vector3(-3, 0, 0), exit = Vector3(17.5, 0, 0),
		text = "OGNI VERSIONE DI TE\nHA IL SUO POSTO",
		boxes = [[-6, 0, 0, 14, 10, 15], [14, 0, 0, 12, 15, 8]],
		plates = [{at = Vector3(-10.5, 0, -5)}, {at = Vector3(-10.5, 0, 5)}],
		movers = [{box = [4.5, 0, -17, 6.9, 6, 5], to = Vector3(4.5, 0, 0), plates = [0, 1]}],
		solution = [["go", -10.5, 0, -5, 0.4], ["split"], ["go", -10.5, 0, 5, 0.4], ["split"],
			["go", -1, 0, 0, 5.5], ["go", 17.5, 0, 0, 0.0]],
	},
	{
		name = "SALITA", echoes = 1, spawn = Vector3(0, 0, 0), exit = Vector3(17.5, 6, 0),
		text = "QUALCUNO TI SOLLEVA\nSEI SEMPRE TU",
		boxes = [[-6, 0, 0, 18, 11, 8], [14, 6, 0, 12, 20, 8]],
		plates = [{at = Vector3(-13, 0, 0)}],
		movers = [{box = [5.5, 0, 0, 4.9, 9, 6], to = Vector3(5.5, 6, 0), plates = [0], speed = 3.0}],
		solution = [["go", -13, 0, 0, 0.4], ["split"], ["go", 5.5, 0, 0, 6.5], ["go", 17.5, 6, 0, 0.0]],
	},
	{
		name = "CATENA", echoes = 2, spawn = Vector3(-9, 0, 0), exit = Vector3(21.5, 0, 0),
		text = "IL PRIMO APRE\nAL SECONDO",
		boxes = [[-12, 0, 0, 12, 13, 8], [4, 0, 0, 8, 9, 11], [19, 0, 0, 10, 16, 8]],
		plates = [{at = Vector3(-15.5, 0, 0)}, {at = Vector3(4, 0, 3.5)}],
		movers = [
			{box = [-3, -9, 0, 5.9, 8, 5], to = Vector3(-3, 0, 0), plates = [0]},
			{box = [11, 14, 0, 5.9, 6, 5], to = Vector3(11, 0, 0), plates = [1], speed = 7.0},
		],
		solution = [["go", -15.5, 0, 0, 0.4], ["split"], ["go", -7.5, 0, 0, 4.0], ["go", 4, 0, 3.5, 0.4], ["split"],
			["go", -7.5, 0, 0, 4.0], ["go", 6, 0, 0, 5.5], ["go", 21.5, 0, 0, 0.0]],
	},
	{
		name = "UNO SOLO", echoes = 1, spawn = Vector3(-7, 0, 0), exit = Vector3(25.5, 0, 0),
		text = "UN SOLO ECO\nDUE LASTRE. DAGLI TEMPO",
		boxes = [[-10, 0, 0, 16, 12, 15], [8, 0, 0, 8, 17, 8], [23, 0, 0, 10, 10, 8]],
		plates = [{at = Vector3(-14.5, 0, -5)}, {at = Vector3(-14.5, 0, 5)}],
		movers = [
			{box = [1, -9, 0, 5.9, 8, 5], to = Vector3(1, 0, 0), plates = [0]},
			{box = [15, 0, -16, 5.9, 6, 5], to = Vector3(15, 0, 0), plates = [1]},
		],
		solution = [["go", -14.5, 0, -5, 8.0], ["go", -14.5, 0, 5, 0.4], ["split"],
			["go", -3.5, 0, 0, 4.0], ["go", 10, 0, 0, 9.0], ["go", 25.5, 0, 0, 0.0]],
	},
	{
		name = "VERSIONI", echoes = 2, spawn = Vector3(-6, 0, 0), exit = Vector3(25.5, 5, 0),
		text = "TUTTE LE STRADE\nCHE NON HAI PRESO",
		boxes = [[-13, 0, 0, 20, 11, 8], [7, 5, 0, 10, 18, 11], [23, 5, 0, 10, 13, 8]],
		plates = [{at = Vector3(-20, 0, 0)}, {at = Vector3(8.5, 5, 3.5)}],
		movers = [
			{box = [-0.5, 0, 0, 4.9, 9, 6], to = Vector3(-0.5, 5, 0), plates = [0], speed = 3.0},
			{box = [15, 5, -16, 5.9, 6, 5], to = Vector3(15, 5, 0), plates = [1]},
		],
		solution = [["go", -20, 0, 0, 0.4], ["split"], ["go", -0.5, 0, 0, 6.5], ["go", 8.5, 5, 3.5, 0.4], ["split"],
			["go", -0.5, 0, 0, 6.5], ["go", 10, 5, 0, 6.0], ["go", 25.5, 5, 0, 0.0]],
	},
]
