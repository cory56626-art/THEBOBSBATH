-- made by tools/bake.py: the order the bones are packed in, which of them also shift, and when each foot lands (seconds into the sound)
return {
	bones = { "Hips", "Waist", "Chest", "Neck", "Head", "LeftUpperArm", "LeftForearm", "LeftPalm", "LeftFingers", "LeftFingerTips", "RightUpperArm", "RightForearm", "RightPalm", "RightFingers", "RightFingerTips", "LeftThigh", "LeftShin", "LeftFoot", "RightThigh", "RightShin", "RightFoot" },
	moves = { 1, 6, 11, 16, 19 },
	runLength = 6.379528,
	runSteps = { 0.020472, 0.35433, 0.65984, 1.0031, 1.3591, 1.6425, 1.9512, 2.2283, 2.5339, 2.8551, 3.1827, 3.5071, 3.7874, 4.1339, 4.4929, 4.7953, 5.1008, 5.4252, 5.7654, 6.0614 },
	prowlLength = 10.127500,
	prowlSteps = { 0.0325, 0.5625, 1.0475, 1.5925, 2.1575, 2.6075, 3.0975, 3.5375, 4.0225, 4.5325, 5.0525, 5.5675, 6.0125, 6.5625, 7.1325, 7.6125, 8.0975, 8.6125, 9.1525, 9.6225 },
	walkLength = 6.846400,
	walkSteps = { 0.0736, 0.8096, 1.7456, 2.4696, 3.5096, 4.1656, 5.1696, 5.8896 },
	-- the same steps in the sound files of the test videos, for the last one before he stands still
	runLast = { 0.026, 0.45, 0.838, 1.274, 1.726, 2.086, 2.478, 2.83, 3.218, 3.626, 4.042, 4.454, 4.81, 5.25, 5.706, 6.09, 6.478, 6.89, 7.322, 7.698 },
	walkLast = { 0.092, 1.012, 2.182, 3.087, 4.387, 5.207, 6.462, 7.362 },
	-- the kill, seconds after the touch: he pulls, he pulls again, it comes off, he lets the rest of you drop, he turns you to his face, you see nothing more, he stands there
	kill = { pull = 1.12, again = 1.42, rip = 1.78, let = 2.1, face = 2.62, off = 3.45, over = 4.6 },
}
