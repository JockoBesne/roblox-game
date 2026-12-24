-- À coller dans la barre de commande de Studio (View › Command Bar), après File › Import 3D de
-- blender/entrainement_Neon.fbx (créateur : le groupe). Haltères de l'arène libre Néon (#224).
-- Monte les paliers dans Workspace.TrainingExport.Neon (Models T0 à T59) : UN haltère par Model, soudé à « Grip »
-- (PrimaryPart, le milieu de la poignée). X = axe de l'haltère, à tenir d'avant en arrière du joueur ; -Z regarde vers
-- l'extérieur : un demi-tour donne celui de l'autre main. Des bonshommes orange (Workspace.TrainingApercu, à ne pas
-- exporter) tiennent les deux. Ensuite : clic droit sur le dossier Neon › Save to File › assets/Training/Neon.rbxm.
-- Relançable.
local ServerStorage = game:GetService("ServerStorage")
local ONLY: { number }? = { 0, 24, 59 } -- les trois modèles de test, comme pour Forest ; nil : les 60

-- Écrit par entrainement_neon.py, ne pas modifier à la main.
-- PARTS : maillage (rayon 1) -> taille puis centre. TIERS : palier -> forme, rayon, demi-écart des têtes, vers
-- l'extérieur, vers le haut, taille du personnage, couleurs (« * » : Neon), nom.
-- <données>
-- stylua: ignore start
local PARTS: { [string]: { number } } = {
	Neon_Gear00Flash = { 0.0600, 0.9180, 1.0600, -0.8900, 0.0000, 0.0000 },
	Neon_Gear00Glow = { 0.1400, 1.6108, 1.8600, -0.4700, 0.0000, 0.0000 },
	Neon_Gear00Metal = { 0.0900, 0.5196, 0.6000, -0.9050, 0.0000, 0.0000 },
	Neon_Gear00Shell = { 0.9600, 1.7321, 2.0000, -0.4800, 0.0000, 0.0000 },
	Neon_Gear01Cone = { 0.0606, 1.7150, 1.6975, -0.6900, 0.0000, 0.0000 },
	Neon_Gear01Flash = { 0.7250, 2.0200, 2.0200, -0.4475, 0.0000, 0.0000 },
	Neon_Gear01Glow = { 0.5150, 1.6000, 1.6000, -0.4575, 0.0000, 0.0000 },
	Neon_Gear01Metal = { 0.8750, 2.0000, 1.9796, -0.4375, 0.0000, 0.0000 },
	Neon_Gear01Shell = { 0.3500, 1.9200, 1.9005, -0.5150, 0.0000, 0.0000 },
	Neon_Gear02Flash = { 0.2892, 1.4386, 1.6612, -0.4254, -0.1438, 0.0000 },
	Neon_Gear02Glow = { 0.5147, 1.4386, 1.6612, -0.6427, 0.1438, 0.0000 },
	Neon_Gear02Metal = { 0.9700, 1.2700, 1.0999, -0.4650, 0.0000, 0.0000 },
	Neon_Gear02Shell = { 0.9500, 1.7129, 1.6459, -0.4750, 0.0000, 0.0000 },
	Neon_Gear03Cone = { 0.0428, 0.5394, 0.6507, -0.6507, 0.3125, 0.0000 },
	Neon_Gear03Flash = { 0.0813, 1.3908, 0.8647, -0.6614, -0.0067, 0.0000 },
	Neon_Gear03Glow = { 0.1284, 1.5105, 1.1044, -0.6764, 0.0532, 0.0000 },
	Neon_Gear03Metal = { 0.7648, 1.3698, 1.2500, -0.3624, -0.1712, 0.0000 },
	Neon_Gear03Shell = { 0.6464, 1.6096, 1.1301, -0.4002, 0.0171, 0.0000 },
	Neon_Gear04Cone = { 0.1513, 0.5586, 0.8495, -0.4790, 0.2621, 0.0000 },
	Neon_Gear04Flash = { 0.2475, 1.4098, 0.7772, -0.6456, 0.1175, 0.0000 },
	Neon_Gear04Glow = { 0.5157, 1.8182, 1.1080, -0.6893, 0.0035, 0.0000 },
	Neon_Gear04Metal = { 0.7411, 0.9079, 0.4617, -0.3505, -0.3413, -0.0230 },
	Neon_Gear04Shell = { 0.9218, 1.8074, 1.0302, -0.4609, 0.0000, 0.0000 },
	Neon_Gear05Cone = { 0.5924, 1.0894, 1.2885, -0.6259, 0.0109, 0.0000 },
	Neon_Gear05Flash = { 0.7380, 1.1574, 1.6981, -0.5531, 0.1576, -0.1173 },
	Neon_Gear05Glow = { 0.7685, 1.8454, 1.2724, -0.5959, 0.0322, 0.0955 },
	Neon_Gear05Metal = { 0.8714, 0.8581, 1.5712, -0.4157, -0.3165, -0.1689 },
	Neon_Gear05Shell = { 0.7547, 1.8592, 1.3484, -0.4418, 0.0092, 0.0851 },
	Neon_Gear06Cone = { 0.6771, 0.3064, 1.2347, -0.4979, 0.2551, 0.0597 },
	Neon_Gear06Flash = { 1.2514, 0.8812, 1.7525, -0.4979, -0.0772, 0.1245 },
	Neon_Gear06Glow = { 1.1949, 0.0573, 1.7326, -0.4979, -0.0535, -0.1195 },
	Neon_Gear06Metal = { 1.3745, 0.8036, 1.6977, -0.4979, 0.0433, 0.0324 },
	Neon_Gear06Shell = { 0.9559, 0.6049, 1.9616, -0.4979, 0.0635, 0.0050 },
	Neon_Gear07Cone = { 0.5956, 0.5956, 0.4499, -0.4786, 0.1149, 0.7514 },
	Neon_Gear07Flash = { 0.7945, 1.2181, 1.0099, -0.4786, 0.2118, -0.0862 },
	Neon_Gear07Glow = { 0.9285, 1.1678, 0.8615, -0.4786, -0.2776, -0.0479 },
	Neon_Gear07Metal = { 0.9485, 1.2252, 1.2543, -0.4543, 0.1914, -0.0383 },
	Neon_Gear07Shell = { 0.9476, 0.9812, 1.8762, -0.4786, 0.0263, 0.0000 },
	Neon_Gear08Cone = { 0.7761, 1.0826, 1.5046, -0.4118, 0.0305, 0.0000 },
	Neon_Gear08Flash = { 0.8180, 1.3883, 1.4850, -0.4264, -0.1235, 0.0140 },
	Neon_Gear08Glow = { 0.8454, 1.4492, 1.4729, -0.4544, -0.0871, 0.0000 },
	Neon_Gear08Metal = { 0.8436, 1.6021, 1.4809, -0.4018, -0.0250, 0.0119 },
	Neon_Gear08Shell = { 0.6969, 1.4650, 1.3938, -0.4118, -0.1148, -0.0079 },
	Neon_Gear09Cone = { 1.1456, 1.7481, 1.5668, -0.4744, 0.0278, 0.0000 },
	Neon_Gear09Flash = { 1.3124, 1.6685, 1.7948, -0.4787, -0.0035, 0.0000 },
	Neon_Gear09Glow = { 0.5385, 1.4447, 0.7095, -0.4445, 0.3377, 0.0000 },
	Neon_Gear09Metal = { 0.8235, 1.8806, 0.9574, -0.3918, 0.0513, 0.0000 },
	Neon_Gear09Shell = { 0.5129, 1.2181, 0.6839, -0.4445, 0.1774, 0.0000 },
	Neon_Gear10Flash = { 0.6150, 1.3700, 1.2400, -0.5725, -0.2350, 0.1400 },
	Neon_Gear10Glow = { 0.9611, 0.8819, 1.7900, -0.4500, 0.0609, 0.0000 },
	Neon_Gear10Metal = { 0.6149, 1.7900, 1.0098, -0.2874, 0.0950, 0.0000 },
	Neon_Gear10Shell = { 0.9235, 1.4100, 1.7200, -0.4500, 0.0650, 0.0000 },
	Neon_Gear11Cone = { 1.2776, 1.1841, 1.2627, -0.7397, 0.0084, 0.0007 },
	Neon_Gear11Flash = { 1.5397, 1.2630, 1.5745, -0.7400, 0.2685, 0.0000 },
	Neon_Gear11Glow = { 2.0096, 1.2791, 2.0552, -0.7400, -0.1504, 0.0000 },
	Neon_Gear11Metal = { 1.8170, 0.8657, 1.8571, -0.7400, 0.0000, 0.0000 },
	Neon_Gear11Shell = { 1.2512, 1.2780, 1.2571, -0.7535, 0.0000, -0.0082 },
	Neon_GripGlow = { 0.9200, 0.3300, 0.3138, -0.0000, 0.0000, 0.0000 },
	Neon_GripMetal = { 1.2000, 0.4000, 0.3804, -0.0000, 0.0000, 0.0000 },
	Neon_GripShell = { 1.0000, 0.2800, 0.2663, -0.0000, 0.0000, 0.0000 },
}
local TIERS: { [number]: { any } } = {
	[0] = { 0, 0.450, 0.620, 0.000, 0.000, 1.000, { Shell = "3B3E47", Metal = "6E7480", Glow = "50545F", Flash = "50545F", Cone = "2E3240" }, "ÉTEINT" },
	[1] = { 0, 0.483, 0.623, 0.000, 0.000, 1.005, { Shell = "24262E", Metal = "7C8290", Glow = "FF8A1F*", Flash = "50545F", Cone = "2E3240" }, "VEILLE" },
	[2] = { 0, 0.517, 0.626, 0.000, 0.000, 1.010, { Shell = "1B1D26", Metal = "8791A3", Glow = "00E5FF*", Flash = "00E5FF*", Cone = "2E3240" }, "CYAN" },
	[3] = { 0, 0.550, 0.629, 0.000, 0.000, 1.015, { Shell = "1B1D26", Metal = "8791A3", Glow = "FF3FD1*", Flash = "FF3FD1*", Cone = "2E3240" }, "MAGENTA" },
	[4] = { 0, 0.583, 0.633, 0.000, 0.000, 1.020, { Shell = "1B1D26", Metal = "8791A3", Glow = "6BFF3A*", Flash = "6BFF3A*", Cone = "2E3240" }, "ACIDE" },
	[5] = { 0, 0.617, 0.636, 0.000, 0.000, 1.025, { Shell = "1D1830", Metal = "8791A3", Glow = "9D4DFF*", Flash = "9D4DFF*", Cone = "2E3240" }, "ULTRAVIOLET" },
	[6] = { 0, 0.650, 0.639, 0.000, 0.000, 1.031, { Shell = "141C33", Metal = "8791A3", Glow = "2F7BFF*", Flash = "2F7BFF*", Cone = "2E3240" }, "ÉLECTRIQUE" },
	[7] = { 0, 0.683, 0.642, 0.000, 0.000, 1.036, { Shell = "2A1E18", Metal = "A08C78", Glow = "FF8A1F*", Flash = "FF8A1F*", Cone = "2E3240" }, "SODIUM" },
	[8] = { 0, 0.717, 0.645, 0.000, 0.000, 1.041, { Shell = "14161D", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "2E3240" }, "DOUBLE TUBE" },
	[9] = { 0, 0.750, 0.648, 0.000, 0.000, 1.046, { Shell = "AEB9CC", Metal = "E2E9F4", Glow = "00E5FF*", Flash = "9D4DFF*", Cone = "2E3240" }, "CHROME" },
	[10] = { 1, 1.200, 0.652, 0.000, 0.250, 1.051, { Shell = "14151B", Metal = "8791A3", Glow = "00E5FF*", Flash = "00E5FF*", Cone = "2A2D38" }, "45 TOURS" },
	[11] = { 1, 1.204, 0.655, 0.000, 0.254, 1.056, { Shell = "14151B", Metal = "8791A3", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "2A2D38" }, "33 TOURS" },
	[12] = { 1, 1.208, 0.658, 0.000, 0.258, 1.061, { Shell = "14151B", Metal = "8791A3", Glow = "FF8A1F*", Flash = "FF3FD1*", Cone = "2A2D38" }, "HOUSE" },
	[13] = { 1, 1.212, 0.661, 0.000, 0.262, 1.066, { Shell = "14151B", Metal = "8791A3", Glow = "EAF6FF*", Flash = "2F7BFF*", Cone = "2A2D38" }, "TECHNO" },
	[14] = { 1, 1.216, 0.664, 0.000, 0.266, 1.071, { Shell = "14151B", Metal = "8791A3", Glow = "6BFF3A*", Flash = "9D4DFF*", Cone = "2A2D38" }, "ACID" },
	[15] = { 1, 1.220, 0.667, 0.000, 0.270, 1.076, { Shell = "1E1440", Metal = "9A8FC0", Glow = "1FFFC0*", Flash = "9D4DFF*", Cone = "35256B" }, "TRANCE" },
	[16] = { 1, 1.224, 0.670, 0.000, 0.274, 1.081, { Shell = "3A0F45", Metal = "B08AC0", Glow = "FF8A1F*", Flash = "FF3FD1*", Cone = "5C1B68" }, "SYNTHWAVE" },
	[17] = { 1, 1.228, 0.674, 0.000, 0.278, 1.086, { Shell = "3A0C18", Metal = "A88890", Glow = "EAF6FF*", Flash = "FF2E63*", Cone = "631527" }, "HARDSTYLE" },
	[18] = { 1, 1.232, 0.677, 0.000, 0.282, 1.092, { Shell = "B9C3D3", Metal = "E8EEF7", Glow = "00E5FF*", Flash = "2F7BFF*", Cone = "8E99AC" }, "DISQUE D'ARGENT" },
	[19] = { 1, 1.236, 0.680, 0.000, 0.286, 1.097, { Shell = "E0A92E", Metal = "FFE08A", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "B07D17" }, "DISQUE D'OR" },
	[20] = { 2, 1.534, 0.683, 0.034, 0.584, 1.102, { Shell = "1B1D26", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "9D4DFF*", Cone = "2E3240" }, "GRAPPE" },
	[21] = { 2, 1.550, 0.686, 0.050, 0.600, 1.107, { Shell = "2A1E18", Metal = "C8AE98", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "2E3240" }, "ESSAIM" },
	[22] = { 2, 1.565, 0.689, 0.065, 0.615, 1.112, { Shell = "141C33", Metal = "A9C0E0", Glow = "1FFFC0*", Flash = "2F7BFF*", Cone = "2E3240" }, "ALVÉOLES" },
	[23] = { 2, 1.580, 0.693, 0.080, 0.630, 1.117, { Shell = "D9A233", Metal = "FFE9A8", Glow = "EAF6FF*", Flash = "FF3FD1*", Cone = "2E3240" }, "RUCHE DORÉE" },
	[24] = { 3, 1.961, 0.696, 0.461, 1.011, 1.122, { Shell = "2B1238", Metal = "D9B8E0", Glow = "FF3FD1*", Flash = "FF8A1F*", Cone = "14101F" }, "JUKE-BOX" },
	[25] = { 3, 1.981, 0.699, 0.481, 1.031, 1.127, { Shell = "14383C", Metal = "D3E2E2", Glow = "1FFFC0*", Flash = "FF2E63*", Cone = "0C1A1C" }, "DINER" },
	[26] = { 3, 2.001, 0.702, 0.501, 1.051, 1.132, { Shell = "4A0F1C", Metal = "E0C0C8", Glow = "FF2E63*", Flash = "EAF6FF*", Cone = "1C080C" }, "ROCK" },
	[27] = { 3, 2.020, 0.705, 0.520, 1.070, 1.137, { Shell = "E6C6DC", Metal = "FFFFFF", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "5A2C50" }, "MILKSHAKE" },
	[28] = { 4, 2.508, 0.752, 1.008, 1.558, 1.142, { Shell = "1A1C2B", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "0C0D14" }, "BORNE" },
	[29] = { 4, 2.533, 0.760, 1.033, 1.583, 1.147, { Shell = "16281C", Metal = "A8D0B0", Glow = "6BFF3A*", Flash = "9D4DFF*", Cone = "08120B" }, "PIXEL" },
	[30] = { 4, 2.558, 0.767, 1.058, 1.608, 1.153, { Shell = "3A2412", Metal = "E8C89A", Glow = "FF8A1F*", Flash = "00E5FF*", Cone = "140C06" }, "HIGH SCORE" },
	[31] = { 4, 2.583, 0.775, 1.083, 1.633, 1.158, { Shell = "0E1016", Metal = "F0D080", Glow = "FF2E63*", Flash = "EAF6FF*", Cone = "1C0610" }, "BOSS FINAL" },
	[32] = { 5, 3.206, 0.962, 1.706, 2.256, 1.163, { Shell = "2A1E24", Metal = "B09A90", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "4A2030" }, "NOUILLES" },
	[33] = { 5, 3.238, 0.971, 1.738, 2.288, 1.168, { Shell = "1E2740", Metal = "A9C0E0", Glow = "00E5FF*", Flash = "EAF6FF*", Cone = "2C3B66" }, "SUSHI" },
	[34] = { 5, 3.270, 0.981, 1.770, 2.320, 1.173, { Shell = "35194A", Metal = "D9B8E0", Glow = "FF3FD1*", Flash = "1FFFC0*", Cone = "5C2B7A" }, "THÉ AUX PERLES" },
	[35] = { 5, 3.302, 0.991, 1.802, 2.352, 1.178, { Shell = "0E1016", Metal = "F0D080", Glow = "9D4DFF*", Flash = "FF8A1F*", Cone = "2C1A44" }, "CANTINE DE MINUIT" },
	[36] = { 6, 4.099, 1.230, 2.599, 3.149, 1.183, { Shell = "24304E", Metal = "C9D6EA", Glow = "00E5FF*", Flash = "FF2E63*", Cone = "0C111E" }, "COUPÉ" },
	[37] = { 6, 4.140, 1.242, 2.640, 3.190, 1.188, { Shell = "D99A1E", Metal = "3A3F4E", Glow = "EAF6FF*", Flash = "FF2E63*", Cone = "16130C" }, "TAXI" },
	[38] = { 6, 4.181, 1.254, 2.681, 3.231, 1.193, { Shell = "D3D9E2", Metal = "5C6678", Glow = "2F7BFF*", Flash = "FF2E63*", Cone = "0C1428" }, "PATROUILLE" },
	[39] = { 6, 4.222, 1.267, 2.722, 3.272, 1.198, { Shell = "101018", Metal = "E2E9F4", Glow = "FF3FD1*", Flash = "9D4DFF*", Cone = "2A0F30" }, "PROTOTYPE" },
	[40] = { 7, 5.240, 1.572, 3.740, 4.290, 1.203, { Shell = "262A3C", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "FF8A1F*", Cone = "3E4562" }, "RÉCLAME" },
	[41] = { 7, 5.293, 1.588, 3.793, 4.343, 1.208, { Shell = "3A1420", Metal = "C8A8B0", Glow = "EAF6FF*", Flash = "FF2E63*", Cone = "5C2032" }, "DERNIÈRE HEURE" },
	[42] = { 7, 5.345, 1.604, 3.845, 4.395, 1.214, { Shell = "D8D4E4", Metal = "8A7FA6", Glow = "9D4DFF*", Flash = "FF3FD1*", Cone = "8E7FC0" }, "CROISIÈRE" },
	[43] = { 7, 5.397, 1.619, 3.897, 4.447, 1.219, { Shell = "D9A233", Metal = "FFE9A8", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "8E6414" }, "ZEPPELIN D'OR" },
	[44] = { 8, 6.700, 2.010, 5.200, 5.750, 1.224, { Shell = "262338", Metal = "B9C0D6", Glow = "FFC27A*", Flash = "FF3FD1*", Cone = "3B2A5E" }, "PAVILLON" },
	[45] = { 8, 6.750, 2.025, 5.250, 5.800, 1.229, { Shell = "1C2C4E", Metal = "A9C0E0", Glow = "EAF6FF*", Flash = "00E5FF*", Cone = "24508A" }, "MAISON BLEUE" },
	[46] = { 8, 6.800, 2.040, 5.300, 5.850, 1.234, { Shell = "E0D4C4", Metal = "FFFFFF", Glow = "1FFFC0*", Flash = "FF8A1F*", Cone = "B0502E" }, "MAISON DE PLAGE" },
	[47] = { 8, 6.850, 2.055, 5.350, 5.900, 1.239, { Shell = "14161D", Metal = "8791A3", Glow = "6BFF3A*", Flash = "9D4DFF*", Cone = "2A2140" }, "MAISON HANTÉE" },
	[48] = { 8, 6.901, 2.070, 5.401, 5.951, 1.244, { Shell = "D8D4E4", Metal = "FFFFFF", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "5A3A8E" }, "VILLA" },
	[49] = { 9, 8.565, 2.570, 7.065, 7.615, 1.249, { Shell = "2A1626", Metal = "D8B27A", Glow = "FF8A1F*", Flash = "FF3FD1*", Cone = "3A1F52" }, "PAGODE" },
	[50] = { 9, 8.629, 2.589, 7.129, 7.679, 1.254, { Shell = "12302A", Metal = "D8B27A", Glow = "1FFFC0*", Flash = "6BFF3A*", Cone = "1C5A4A" }, "PAGODE DE JADE" },
	[51] = { 9, 8.694, 2.608, 7.194, 7.744, 1.259, { Shell = "D3E2F0", Metal = "F4F8FF", Glow = "00E5FF*", Flash = "2F7BFF*", Cone = "4A7AB0" }, "PAGODE DE GLACE" },
	[52] = { 9, 8.758, 2.627, 7.258, 7.808, 1.264, { Shell = "0E1030", Metal = "C9B8FF", Glow = "EAF6FF*", Flash = "9D4DFF*", Cone = "2A2A78" }, "PAGODE CÉLESTE" },
	[53] = { 9, 8.822, 2.647, 7.322, 7.872, 1.269, { Shell = "3A0C18", Metal = "FFE9A8", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "D9A233" }, "PAGODE D'OR" },
	[54] = { 10, 10.950, 3.285, 9.450, 10.000, 1.275, { Shell = "1B1D26", Metal = "8791A3", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "2E3240" }, "RUELLE" },
	[55] = { 10, 11.033, 3.310, 9.533, 10.083, 1.280, { Shell = "2E1F2A", Metal = "A89098", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "2E3240" }, "MARCHÉ DE NUIT" },
	[56] = { 10, 11.115, 3.334, 9.615, 10.165, 1.285, { Shell = "3A4150", Metal = "C9D0DC", Glow = "1FFFC0*", Flash = "EAF6FF*", Cone = "2E3240" }, "PORT SPATIAL" },
	[57] = { 10, 11.197, 3.359, 9.697, 10.247, 1.290, { Shell = "141C33", Metal = "A9C0E0", Glow = "2F7BFF*", Flash = "00E5FF*", Cone = "2E3240" }, "CENTRE D'AFFAIRES" },
	[58] = { 10, 11.279, 3.384, 9.779, 10.329, 1.295, { Shell = "D8D4E4", Metal = "FFFFFF", Glow = "FF3FD1*", Flash = "9D4DFF*", Cone = "2E3240" }, "VILLE HAUTE" },
	[59] = { 11, 14.000, 4.200, 12.500, 13.050, 1.300, { Shell = "1C1440", Metal = "E0C8FF", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "4B1F7A" }, "PLANÈTE NÉON" },
}
-- stylua: ignore end
-- </données>

local sources = ServerStorage:FindFirstChild("DecorSources") or Instance.new("Folder")
sources.Name = "DecorSources"
sources.Parent = ServerStorage
for _, d in workspace:GetDescendants() do
	if d:IsA("MeshPart") and PARTS[d.Name] then
		local old = sources:FindFirstChild(d.Name)
		if old then
			old:Destroy()
		end
		local model = d.Parent
		d.Parent = sources
		if model and model ~= workspace and model:IsA("Model") and #model:GetDescendants() == 0 then
			model:Destroy() -- modèle vide laissé par l'import
		end
	end
end
local function source(name: string): MeshPart
	local s = sources:FindFirstChild(name)
	assert(s and s:IsA("MeshPart"), "maillage introuvable : " .. name .. " (importer le FBX)")
	return s
end
-- Les têtes sont vers -X de la poignée : si l'import les met de l'autre côté, il faut tout retourner.
local TURN = if source("Neon_Gear00Shell").Position.X < source("Neon_GripShell").Position.X
	then CFrame.identity
	else CFrame.Angles(0, math.pi, 0)

local function fresh(name: string): Folder
	local old = workspace:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = workspace
	return folder
end
local export, preview = fresh("TrainingExport"), fresh("TrainingApercu")
local folder = Instance.new("Folder")
folder.Name = "Neon"
folder.Parent = export

local function off(part: BasePart, anchored: boolean)
	part.Anchored, part.Massless = anchored, true
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
end

local function paint(part: BasePart, color: string, hex: string)
	part.Color = Color3.fromHex(hex:sub(1, 6))
	part.Material = if hex:sub(7) == "*"
		then Enum.Material.Neon
		elseif color == "Metal" then Enum.Material.Metal
		else Enum.Material.SmoothPlastic
end

local function build(tier: number): Model
	local shape, r, gap, out, up, body, colors = table.unpack(TIERS[tier])
	local model = Instance.new("Model")
	model.Name = "T" .. tier
	local grip = Instance.new("Part")
	grip.Name = "Grip"
	grip.Size = Vector3.one * 0.2
	grip.Transparency = 1
	grip.CastShadow = false
	off(grip, false)
	grip.Parent = model
	model.PrimaryPart = grip

	local function hold(part: BasePart, at: CFrame)
		part.CFrame = grip.CFrame * at
		off(part, false)
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = grip, part
		weld.Parent = part
		part.Parent = model
	end
	local function mesh(name: string, color: string, scale: number, at: CFrame)
		local d, s = PARTS[name], source(name)
		local size = Vector3.new(d[1], d[2], d[3])
		local ratio = s.Size / size -- l'import grossit tout d'un même facteur : sinon le maillage est tourné ou périmé
		assert((ratio / ratio.X - Vector3.one).Magnitude < 0.03, "proportions : " .. name .. " " .. tostring(ratio))
		local m = s:Clone()
		m:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
		m.Name = color
		m.Size = size * scale
		m.CollisionFidelity = Enum.CollisionFidelity.Box
		paint(m, color, colors[color])
		hold(m, at * CFrame.new(Vector3.new(d[4], d[5], d[6]) * scale) * TURN)
	end
	local function rod(name: string, a: Vector3, b: Vector3, radius: number)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = Enum.PartType.Cylinder -- son axe est X
		p.Size = Vector3.new((b - a).Magnitude, radius * 2, radius * 2)
		paint(p, "Metal", colors.Metal)
		hold(p, CFrame.lookAt((a + b) / 2, b) * CFrame.Angles(0, math.pi / 2, 0))
	end

	local center = Vector3.new(0, up, -out)
	for color in colors do
		if PARTS["Neon_Grip" .. color] then
			mesh("Neon_Grip" .. color, color, body, CFrame.identity)
		end
		local name = string.format("Neon_Gear%02d%s", shape, color)
		if PARTS[name] then
			for _, turn in { 0, math.pi } do
				mesh(name, color, r, CFrame.new(center) * CFrame.Angles(0, turn, 0) * CFrame.new(-gap, 0, 0))
			end
		end
	end
	local reach = Vector3.new(gap + 0.05 * r, 0, 0)
	rod("Axe", center - reach, center + reach, math.max(0.11, 0.07 * r))
	if up > 0 then -- l'haltère monte et s'écarte : deux bras le relient à la poignée
		for _, e in { -1, 1 } do
			local top = center + Vector3.new(e * gap * 0.8, 0, 0)
			rod("Bras", Vector3.new(e * 0.53 * body, 0, 0), top, math.max(0.13 * body, 0.05 * r))
		end
	end
	return model
end

-- Bonhomme de dos, bras levés, à sa taille du palier (Controllers/ExerciseGear.size) ; ses mains : HAND * taille.
local HAND = Vector3.new(2.35, 5.25, 0)
local function dummy(at: CFrame, size: number)
	local function block(c: Vector3, s: Vector3, turn: CFrame)
		local p = Instance.new("Part")
		p.Size = s * size
		p.CFrame = at * CFrame.new(c * size) * turn
		p.Color, p.Material = Color3.fromHex("F2811D"), Enum.Material.SmoothPlastic
		off(p, true)
		p.Parent = preview
	end
	block(Vector3.new(0, 3, 0), Vector3.new(2, 2, 1), CFrame.identity)
	block(Vector3.new(0, 4.62, 0), Vector3.one * 1.2, CFrame.identity)
	for _, e in { -1, 1 } do
		block(Vector3.new(e * 0.52, 1, 0), Vector3.new(0.96, 2, 1), CFrame.identity)
		block(Vector3.new(e * 1.85, 4.42, 0), Vector3.new(0.8, 1.95, 0.8), CFrame.Angles(0, 0, -e * math.rad(31)))
	end
end

local tiers = ONLY or {}
if not ONLY then
	for tier = 0, 59 do
		table.insert(tiers, tier)
	end
end
local x = 0
for _, tier in tiers do
	local _, r, _, out, _, body = table.unpack(TIERS[tier])
	local half = HAND.X * body + out + r * 1.2 + 3
	x += half
	local at = CFrame.new(x, 0, 0)
	dummy(at, body)
	for _, e in { -1, 1 } do -- main droite (+X) : l'extérieur du modèle (-Z) vers +X ; main gauche : un demi-tour
		local model = build(tier)
		local hand = at * CFrame.new(HAND.X * e * body, HAND.Y * body, 0) * CFrame.Angles(0, -e * math.pi / 2, 0)
		if e == 1 then
			model.Parent = folder
		else
			for _, p in model:GetDescendants() do
				if p:IsA("BasePart") then
					p.Anchored = true
				end
			end
			model.Parent = preview
		end
		model:PivotTo(hand)
	end
	x += half
end

-- Contrôle du contrat : réglages, soudures, pièces entières.
for _, tier in tiers do
	local model = folder["T" .. tier] :: Model
	local grip, parts = model.PrimaryPart :: BasePart, 0
	assert(grip.Name == "Grip", "PrimaryPart de " .. model.Name)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			assert(not (p.Anchored or p.CanCollide or p.CanTouch or p.CanQuery), "réglage : " .. p:GetFullName())
			assert(p == grip or p:FindFirstChildOfClass("WeldConstraint"), "soudure : " .. p:GetFullName())
			parts += 1
		end
	end
	print(model.Name, TIERS[tier][8], parts .. " pièces", model:GetExtentsSize(), "OK")
end
