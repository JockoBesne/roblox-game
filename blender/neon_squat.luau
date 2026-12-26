-- À lancer dans Studio (barre de commande, ou module), après File › Import 3D de blender/neon_squat.fbx (créateur : le
-- groupe). Matériel de l'arène libre Néon (#224), au curl (les noms « Squat » datent d'un essai).
-- Monte les 60 paliers dans Workspace.TrainingExport.Neon (Models T0 à T59) : le PrimaryPart « Grip » est au milieu des
-- deux mains, X le long de la barre vers la droite du joueur, Y vers le haut, l'avant du joueur vers -Z ; le beau côté des
-- poids regarde +Z, vers la caméra qui est dans son dos. Des bonshommes orange et des numéros (Workspace.TrainingApercu,
-- à ne pas exporter) donnent l'échelle. Ensuite : clic droit sur le dossier Neon › Save to File ›
-- assets/Training/Neon.rbxm. Relançable. Dans une copie locale, jamais dans « Partie ».
local ServerStorage = game:GetService("ServerStorage")

-- Écrit par neon_squat.py, ne pas modifier à la main.
-- PARTS : maillage -> taille puis centre (poids de rayon 1, Berceau en studs). TIERS : palier -> forme, rayon, du milieu au
-- poids, hauteur du poids, taille du personnage, rayon et bout des manchons, disques, couleurs (« * » : Neon), nom.
-- <données>
-- stylua: ignore start
local PARTS: { [string]: { number } } = {
	NeonSquat_R00Flash = { 0.0400, 1.0392, 1.2000, 0.3300, 0.0000, 0.0000 },
	NeonSquat_R00Glow = { 0.0800, 1.6454, 1.9000, 0.1600, 0.0000, 0.0000 },
	NeonSquat_R00Metal = { 0.0600, 0.5196, 0.6000, 0.3300, 0.0000, 0.0000 },
	NeonSquat_R00Shell = { 0.3200, 1.7321, 2.0000, 0.1600, 0.0000, 0.0000 },
	NeonSquat_L00Flash = { 0.0400, 1.0392, 1.2000, -0.3300, 0.0000, 0.0000 },
	NeonSquat_L00Glow = { 0.0800, 1.6454, 1.9000, -0.1600, 0.0000, 0.0000 },
	NeonSquat_L00Metal = { 0.0600, 0.5196, 0.6000, -0.3300, 0.0000, 0.0000 },
	NeonSquat_L00Shell = { 0.3200, 1.7321, 2.0000, -0.1600, 0.0000, 0.0000 },
	NeonSquat_R01Cone = { 1.6975, 1.7150, 0.0606, -0.0000, 0.0000, 0.2525 },
	NeonSquat_R01Flash = { 2.0200, 2.0200, 0.7250, -0.0000, 0.0000, 0.0100 },
	NeonSquat_R01Glow = { 1.6000, 1.6000, 0.5150, -0.0000, 0.0000, 0.0200 },
	NeonSquat_R01Metal = { 1.9796, 2.0000, 0.8750, -0.0000, 0.0000, 0.0000 },
	NeonSquat_R01Shell = { 1.9005, 1.9200, 0.3500, -0.0000, 0.0000, 0.0775 },
	NeonSquat_L01Cone = { 1.6975, 1.7150, 0.0606, 0.0000, 0.0000, 0.2525 },
	NeonSquat_L01Flash = { 2.0200, 2.0200, 0.7250, -0.0000, 0.0000, 0.0100 },
	NeonSquat_L01Glow = { 1.6000, 1.6000, 0.5150, 0.0000, 0.0000, 0.0200 },
	NeonSquat_L01Metal = { 1.9796, 2.0000, 0.8750, -0.0000, 0.0000, 0.0000 },
	NeonSquat_L01Shell = { 1.9005, 1.9200, 0.3500, 0.0000, 0.0000, 0.0775 },
	NeonSquat_R02Flash = { 1.6612, 1.4386, 0.2892, -0.0000, -0.1438, -0.0396 },
	NeonSquat_R02Glow = { 1.6612, 1.4386, 0.5147, -0.0000, 0.1438, 0.1777 },
	NeonSquat_R02Metal = { 1.0999, 1.2700, 0.9700, -0.0000, 0.0000, -0.0000 },
	NeonSquat_R02Shell = { 1.6459, 1.7129, 0.9500, -0.0000, 0.0000, 0.0100 },
	NeonSquat_L02Flash = { 1.6612, 1.4386, 0.2892, -0.0000, -0.1438, -0.0396 },
	NeonSquat_L02Glow = { 1.6612, 1.4386, 0.5147, 0.0000, 0.1438, 0.1777 },
	NeonSquat_L02Metal = { 1.0999, 1.2700, 0.9700, 0.0000, 0.0000, -0.0000 },
	NeonSquat_L02Shell = { 1.6459, 1.7129, 0.9500, 0.0000, 0.0000, 0.0100 },
	NeonSquat_R03Cone = { 0.6507, 0.5394, 0.0428, -0.0000, 0.3125, 0.2882 },
	NeonSquat_R03Flash = { 0.8647, 1.3908, 0.0813, -0.0000, -0.0067, 0.2989 },
	NeonSquat_R03Glow = { 1.1044, 1.5105, 0.1284, -0.0000, 0.0532, 0.3139 },
	NeonSquat_R03Metal = { 1.2500, 1.3698, 0.7648, -0.0000, -0.1712, -0.0000 },
	NeonSquat_R03Shell = { 1.1301, 1.6096, 0.6464, -0.0000, 0.0171, 0.0378 },
	NeonSquat_L03Cone = { 0.6507, 0.5394, 0.0428, 0.0000, 0.3125, 0.2882 },
	NeonSquat_L03Flash = { 0.8647, 1.3908, 0.0813, 0.0000, -0.0067, 0.2989 },
	NeonSquat_L03Glow = { 1.1044, 1.5105, 0.1284, 0.0000, 0.0532, 0.3139 },
	NeonSquat_L03Metal = { 1.2500, 1.3698, 0.7648, 0.0000, -0.1712, -0.0000 },
	NeonSquat_L03Shell = { 1.1301, 1.6096, 0.6464, 0.0000, 0.0171, 0.0378 },
	NeonSquat_R04Cone = { 0.8495, 0.5586, 0.1513, -0.0000, 0.2621, 0.0154 },
	NeonSquat_R04Flash = { 0.7772, 1.4098, 0.2475, -0.0000, 0.1175, 0.1821 },
	NeonSquat_R04Glow = { 1.1080, 1.8182, 0.5157, -0.0000, 0.0035, 0.2257 },
	NeonSquat_R04Metal = { 0.4617, 0.9079, 0.7411, -0.0230, -0.3413, -0.1130 },
	NeonSquat_R04Shell = { 1.0302, 1.8074, 0.9218, -0.0000, 0.0000, -0.0027 },
	NeonSquat_L04Cone = { 0.8495, 0.5586, 0.1513, 0.0000, 0.2621, 0.0154 },
	NeonSquat_L04Flash = { 0.7772, 1.4098, 0.2475, 0.0000, 0.1175, 0.1821 },
	NeonSquat_L04Glow = { 1.1080, 1.8182, 0.5157, 0.0000, 0.0035, 0.2257 },
	NeonSquat_L04Metal = { 0.4617, 0.9079, 0.7411, 0.0230, -0.3413, -0.1130 },
	NeonSquat_L04Shell = { 1.0302, 1.8074, 0.9218, 0.0000, 0.0000, -0.0027 },
	NeonSquat_R05Cone = { 1.2885, 1.0894, 0.5924, -0.0000, 0.0109, 0.1458 },
	NeonSquat_R05Flash = { 1.6981, 1.1574, 0.7380, -0.1173, 0.1576, 0.0730 },
	NeonSquat_R05Glow = { 1.2724, 1.8454, 0.7685, 0.0955, 0.0322, 0.1158 },
	NeonSquat_R05Metal = { 1.5712, 0.8581, 0.8714, -0.1689, -0.3165, -0.0644 },
	NeonSquat_R05Shell = { 1.3484, 1.8592, 0.7547, 0.0851, 0.0092, -0.0383 },
	NeonSquat_L05Cone = { 1.2885, 1.0894, 0.5924, 0.0000, 0.0109, 0.1458 },
	NeonSquat_L05Flash = { 1.6981, 1.1574, 0.7380, 0.1173, 0.1576, 0.0730 },
	NeonSquat_L05Glow = { 1.2724, 1.8454, 0.7685, -0.0955, 0.0322, 0.1158 },
	NeonSquat_L05Metal = { 1.5712, 0.8581, 0.8714, 0.1689, -0.3165, -0.0644 },
	NeonSquat_L05Shell = { 1.3484, 1.8592, 0.7547, -0.0851, 0.0092, -0.0383 },
	NeonSquat_R06Cone = { 1.2347, 0.3064, 0.6771, 0.0597, 0.2551, 0.0000 },
	NeonSquat_R06Flash = { 1.7525, 0.8812, 1.2514, 0.1245, -0.0772, 0.0000 },
	NeonSquat_R06Glow = { 1.7326, 0.0573, 1.1949, -0.1195, -0.0535, 0.0000 },
	NeonSquat_R06Metal = { 1.6977, 0.8036, 1.3745, 0.0324, 0.0433, 0.0000 },
	NeonSquat_R06Shell = { 1.9616, 0.6049, 0.9559, 0.0050, 0.0635, 0.0000 },
	NeonSquat_L06Cone = { 1.2347, 0.3064, 0.6771, -0.0597, 0.2551, 0.0000 },
	NeonSquat_L06Flash = { 1.7525, 0.8812, 1.2514, -0.1245, -0.0772, 0.0000 },
	NeonSquat_L06Glow = { 1.7326, 0.0573, 1.1949, 0.1195, -0.0535, 0.0000 },
	NeonSquat_L06Metal = { 1.6977, 0.8036, 1.3745, -0.0324, 0.0433, 0.0000 },
	NeonSquat_L06Shell = { 1.9616, 0.6049, 0.9559, -0.0050, 0.0635, 0.0000 },
	NeonSquat_R07Cone = { 0.4499, 0.5956, 0.5956, 0.7514, 0.1149, 0.0124 },
	NeonSquat_R07Flash = { 1.0099, 1.2181, 0.7945, -0.0862, 0.2118, 0.0124 },
	NeonSquat_R07Glow = { 0.8615, 1.1678, 0.9285, -0.0479, -0.2776, 0.0124 },
	NeonSquat_R07Metal = { 1.2543, 1.2252, 0.9485, -0.0383, 0.1914, -0.0120 },
	NeonSquat_R07Shell = { 1.8762, 0.9812, 0.9476, -0.0000, 0.0263, 0.0124 },
	NeonSquat_L07Cone = { 0.4499, 0.5956, 0.5956, -0.7514, 0.1149, 0.0124 },
	NeonSquat_L07Flash = { 1.0099, 1.2181, 0.7945, 0.0862, 0.2118, 0.0124 },
	NeonSquat_L07Glow = { 0.8615, 1.1678, 0.9285, 0.0479, -0.2776, 0.0124 },
	NeonSquat_L07Metal = { 1.2543, 1.2252, 0.9485, 0.0383, 0.1914, -0.0120 },
	NeonSquat_L07Shell = { 1.8762, 0.9812, 0.9476, 0.0000, 0.0263, 0.0124 },
	NeonSquat_R08Cone = { 1.5046, 1.0826, 0.7761, -0.0000, 0.0305, -0.0167 },
	NeonSquat_R08Flash = { 1.4850, 1.3883, 0.8180, 0.0140, -0.1235, -0.0021 },
	NeonSquat_R08Glow = { 1.4729, 1.4492, 0.8454, -0.0000, -0.0871, 0.0258 },
	NeonSquat_R08Metal = { 1.4809, 1.6021, 0.8436, 0.0119, -0.0250, -0.0267 },
	NeonSquat_R08Shell = { 1.3938, 1.4650, 0.6969, -0.0079, -0.1148, -0.0167 },
	NeonSquat_L08Cone = { 1.5046, 1.0826, 0.7761, 0.0000, 0.0305, -0.0167 },
	NeonSquat_L08Flash = { 1.4850, 1.3883, 0.8180, -0.0140, -0.1235, -0.0021 },
	NeonSquat_L08Glow = { 1.4729, 1.4492, 0.8454, 0.0000, -0.0871, 0.0258 },
	NeonSquat_L08Metal = { 1.4809, 1.6021, 0.8436, -0.0119, -0.0250, -0.0267 },
	NeonSquat_L08Shell = { 1.3938, 1.4650, 0.6969, 0.0079, -0.1148, -0.0167 },
	NeonSquat_R09Cone = { 1.5668, 1.7481, 1.1456, -0.0000, 0.0278, -0.0043 },
	NeonSquat_R09Flash = { 1.7948, 1.6685, 1.3124, -0.0000, -0.0035, 0.0000 },
	NeonSquat_R09Glow = { 0.7095, 1.4447, 0.5385, -0.0000, 0.3377, -0.0342 },
	NeonSquat_R09Metal = { 0.9574, 1.8806, 0.8235, -0.0000, 0.0513, -0.0869 },
	NeonSquat_R09Shell = { 0.6839, 1.2181, 0.5129, -0.0000, 0.1774, -0.0342 },
	NeonSquat_L09Cone = { 1.5668, 1.7481, 1.1456, -0.0000, 0.0278, -0.0043 },
	NeonSquat_L09Flash = { 1.7948, 1.6685, 1.3124, -0.0000, -0.0035, 0.0000 },
	NeonSquat_L09Glow = { 0.7095, 1.4447, 0.5385, 0.0000, 0.3377, -0.0342 },
	NeonSquat_L09Metal = { 0.9574, 1.8806, 0.8235, 0.0000, 0.0513, -0.0869 },
	NeonSquat_L09Shell = { 0.6839, 1.2181, 0.5129, 0.0000, 0.1774, -0.0342 },
	NeonSquat_R10Flash = { 1.4850, 1.8475, 0.7179, -0.0825, 0.2138, 0.0160 },
	NeonSquat_R10Glow = { 2.0000, 1.1560, 1.0392, -0.0000, 0.0680, 0.0000 },
	NeonSquat_R10Metal = { 0.2598, 0.3300, 0.3000, -0.0400, 0.9550, -0.0300 },
	NeonSquat_R10Shell = { 1.9600, 1.6100, 1.0184, -0.0000, -0.0150, 0.0000 },
	NeonSquat_L10Flash = { 1.4850, 1.8475, 0.7179, 0.0825, 0.2138, 0.0160 },
	NeonSquat_L10Glow = { 2.0000, 1.1560, 1.0392, 0.0000, 0.0680, 0.0000 },
	NeonSquat_L10Metal = { 0.2598, 0.3300, 0.3000, 0.0400, 0.9550, -0.0300 },
	NeonSquat_L10Shell = { 1.9600, 1.6100, 1.0184, 0.0000, -0.0150, 0.0000 },
	NeonSquat_R11Cone = { 2.0001, 1.0818, 2.0526, -0.0000, 0.0178, 0.0000 },
	NeonSquat_R11Flash = { 1.6172, 1.1462, 1.6046, 0.0265, 0.1469, 0.0000 },
	NeonSquat_R11Glow = { 2.1464, 0.9784, 2.2023, -0.0000, -0.0583, 0.0000 },
	NeonSquat_R11Metal = { 1.8489, 0.5082, 1.8947, -0.0000, 0.0000, 0.0000 },
	NeonSquat_R11Shell = { 1.2665, 1.2788, 1.2787, -0.0050, 0.0004, -0.0002 },
	NeonSquat_PontFlash = { 1.0857, 0.4020, 0.1550, -0.0000, 0.8840, 0.0500 },
	NeonSquat_PontGlow = { 1.0721, 0.1105, 0.2150, -0.0000, 0.6578, 0.0500 },
	NeonSquat_PontMetal = { 1.0947, 0.4700, 0.1736, -0.0000, 0.8250, 0.0500 },
	NeonSquat_PontShell = { 1.0721, 0.0500, 0.1700, -0.0000, 0.6200, 0.0500 },
	NeonSquat_BerceauGlow = { 20.6714, 5.5281, 3.2953, -0.0000, 6.4213, 0.0000 },
	NeonSquat_BerceauMetal = { 18.6879, 8.3281, 1.3000, -0.0000, 3.8259, -0.0000 },
}
local TIERS: { [number]: { any } } = {
	[0] = { 0, 0.720, 2.320, 0.000, 1.000, 0.170, 3.036, 1, { Shell = "3B3E47", Metal = "6E7480", Glow = "50545F", Flash = "50545F", Cone = "2E3240" }, "ÉTEINT" },
	[1] = { 0, 0.748, 2.332, 0.000, 1.005, 0.171, 3.058, 1, { Shell = "24262E", Metal = "7C8290", Glow = "FF8A1F*", Flash = "50545F", Cone = "2E3240" }, "VEILLE" },
	[2] = { 0, 0.776, 2.344, 0.000, 1.010, 0.172, 3.368, 2, { Shell = "1B1D26", Metal = "8791A3", Glow = "00E5FF*", Flash = "00E5FF*", Cone = "2E3240" }, "CYAN" },
	[3] = { 0, 0.803, 2.355, 0.000, 1.015, 0.173, 3.400, 2, { Shell = "1B1D26", Metal = "8791A3", Glow = "FF3FD1*", Flash = "FF3FD1*", Cone = "2E3240" }, "MAGENTA" },
	[4] = { 0, 0.831, 2.367, 0.000, 1.020, 0.173, 3.740, 3, { Shell = "1B1D26", Metal = "8791A3", Glow = "6BFF3A*", Flash = "6BFF3A*", Cone = "2E3240" }, "ACIDE" },
	[5] = { 0, 0.859, 2.379, 0.000, 1.025, 0.174, 3.782, 3, { Shell = "1D1830", Metal = "8791A3", Glow = "9D4DFF*", Flash = "9D4DFF*", Cone = "2E3240" }, "ULTRAVIOLET" },
	[6] = { 0, 0.887, 2.391, 0.000, 1.031, 0.175, 4.153, 4, { Shell = "141C33", Metal = "8791A3", Glow = "2F7BFF*", Flash = "2F7BFF*", Cone = "2E3240" }, "ÉLECTRIQUE" },
	[7] = { 0, 0.914, 2.403, 0.000, 1.036, 0.176, 4.206, 4, { Shell = "2A1E18", Metal = "A08C78", Glow = "FF8A1F*", Flash = "FF8A1F*", Cone = "2E3240" }, "SODIUM" },
	[8] = { 0, 0.942, 2.414, 0.000, 1.041, 0.177, 4.607, 5, { Shell = "14161D", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "2E3240" }, "DOUBLE TUBE" },
	[9] = { 0, 0.970, 2.426, 0.000, 1.046, 0.178, 4.671, 5, { Shell = "AEB9CC", Metal = "E2E9F4", Glow = "00E5FF*", Flash = "9D4DFF*", Cone = "2E3240" }, "CHROME" },
	[10] = { 1, 1.200, 3.524, 0.000, 1.051, 0.179, 3.524, 1, { Shell = "14151B", Metal = "8791A3", Glow = "00E5FF*", Flash = "00E5FF*", Cone = "2A2D38" }, "45 TOURS" },
	[11] = { 1, 1.204, 3.539, 0.000, 1.056, 0.180, 3.539, 1, { Shell = "14151B", Metal = "8791A3", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "2A2D38" }, "33 TOURS" },
	[12] = { 1, 1.208, 3.554, 0.000, 1.061, 0.180, 3.554, 1, { Shell = "14151B", Metal = "8791A3", Glow = "FF8A1F*", Flash = "FF3FD1*", Cone = "2A2D38" }, "HOUSE" },
	[13] = { 1, 1.212, 3.570, 0.000, 1.066, 0.181, 3.570, 1, { Shell = "14151B", Metal = "8791A3", Glow = "EAF6FF*", Flash = "2F7BFF*", Cone = "2A2D38" }, "TECHNO" },
	[14] = { 1, 1.216, 3.585, 0.000, 1.071, 0.182, 3.585, 1, { Shell = "14151B", Metal = "8791A3", Glow = "6BFF3A*", Flash = "9D4DFF*", Cone = "2A2D38" }, "ACID" },
	[15] = { 1, 1.220, 3.600, 0.000, 1.076, 0.183, 3.600, 1, { Shell = "1E1440", Metal = "9A8FC0", Glow = "1FFFC0*", Flash = "9D4DFF*", Cone = "35256B" }, "TRANCE" },
	[16] = { 1, 1.224, 3.615, 0.000, 1.081, 0.184, 3.615, 1, { Shell = "3A0F45", Metal = "B08AC0", Glow = "FF8A1F*", Flash = "FF3FD1*", Cone = "5C1B68" }, "SYNTHWAVE" },
	[17] = { 1, 1.228, 3.630, 0.000, 1.086, 0.185, 3.630, 1, { Shell = "3A0C18", Metal = "A88890", Glow = "EAF6FF*", Flash = "FF2E63*", Cone = "631527" }, "HARDSTYLE" },
	[18] = { 1, 1.232, 3.646, 0.000, 1.092, 0.186, 3.646, 1, { Shell = "B9C3D3", Metal = "E8EEF7", Glow = "00E5FF*", Flash = "2F7BFF*", Cone = "8E99AC" }, "DISQUE D'ARGENT" },
	[19] = { 1, 1.236, 3.661, 0.000, 1.097, 0.186, 3.661, 1, { Shell = "E0A92E", Metal = "FFE08A", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "B07D17" }, "DISQUE D'OR" },
	[20] = { 2, 1.534, 3.698, 0.000, 1.102, 0.187, 3.698, 1, { Shell = "1B1D26", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "9D4DFF*", Cone = "2E3240" }, "GRAPPE" },
	[21] = { 2, 1.550, 3.722, 0.000, 1.107, 0.188, 3.722, 1, { Shell = "2A1E18", Metal = "C8AE98", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "2E3240" }, "ESSAIM" },
	[22] = { 2, 1.565, 3.746, 0.000, 1.112, 0.189, 3.746, 1, { Shell = "141C33", Metal = "A9C0E0", Glow = "1FFFC0*", Flash = "2F7BFF*", Cone = "2E3240" }, "ALVÉOLES" },
	[23] = { 2, 1.580, 3.770, 0.000, 1.117, 0.190, 3.770, 1, { Shell = "D9A233", Metal = "FFE9A8", Glow = "EAF6FF*", Flash = "FF3FD1*", Cone = "2E3240" }, "RUCHE DORÉE" },
	[24] = { 3, 1.961, 3.694, 0.157, 1.122, 0.191, 3.694, 1, { Shell = "2B1238", Metal = "D9B8E0", Glow = "FF3FD1*", Flash = "FF8A1F*", Cone = "14101F" }, "JUKE-BOX" },
	[25] = { 3, 1.981, 3.718, 0.158, 1.127, 0.192, 3.718, 1, { Shell = "14383C", Metal = "D3E2E2", Glow = "1FFFC0*", Flash = "FF2E63*", Cone = "0C1A1C" }, "DINER" },
	[26] = { 3, 2.001, 3.741, 0.160, 1.132, 0.192, 3.741, 1, { Shell = "4A0F1C", Metal = "E0C0C8", Glow = "FF2E63*", Flash = "EAF6FF*", Cone = "1C080C" }, "ROCK" },
	[27] = { 3, 2.020, 3.765, 0.162, 1.137, 0.193, 3.765, 1, { Shell = "E6C6DC", Metal = "FFFFFF", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "5A2C50" }, "MILKSHAKE" },
	[28] = { 4, 2.508, 3.902, 0.502, 1.142, 0.194, 3.902, 1, { Shell = "1A1C2B", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "0C0D14" }, "BORNE" },
	[29] = { 4, 2.533, 3.927, 0.507, 1.147, 0.195, 3.927, 1, { Shell = "16281C", Metal = "A8D0B0", Glow = "6BFF3A*", Flash = "9D4DFF*", Cone = "08120B" }, "PIXEL" },
	[30] = { 4, 2.558, 3.953, 0.512, 1.153, 0.196, 3.953, 1, { Shell = "3A2412", Metal = "E8C89A", Glow = "FF8A1F*", Flash = "00E5FF*", Cone = "140C06" }, "HIGH SCORE" },
	[31] = { 4, 2.583, 3.978, 0.517, 1.158, 0.197, 3.978, 1, { Shell = "0E1016", Metal = "F0D080", Glow = "FF2E63*", Flash = "EAF6FF*", Cone = "1C0610" }, "BOSS FINAL" },
	[32] = { 5, 3.206, 5.656, 1.154, 1.163, 0.198, 5.656, 1, { Shell = "2A1E24", Metal = "B09A90", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "4A2030" }, "NOUILLES" },
	[33] = { 5, 3.238, 5.698, 1.166, 1.168, 0.199, 5.698, 1, { Shell = "1E2740", Metal = "A9C0E0", Glow = "00E5FF*", Flash = "EAF6FF*", Cone = "2C3B66" }, "SUSHI" },
	[34] = { 5, 3.270, 5.741, 1.177, 1.173, 0.199, 5.741, 1, { Shell = "35194A", Metal = "D9B8E0", Glow = "FF3FD1*", Flash = "1FFFC0*", Cone = "5C2B7A" }, "THÉ AUX PERLES" },
	[35] = { 5, 3.302, 5.783, 1.189, 1.178, 0.200, 5.783, 1, { Shell = "0E1016", Metal = "F0D080", Glow = "9D4DFF*", Flash = "FF8A1F*", Cone = "2C1A44" }, "CANTINE DE MINUIT" },
	[36] = { 6, 4.099, 6.704, 0.164, 1.183, 0.201, 6.704, 1, { Shell = "24304E", Metal = "C9D6EA", Glow = "00E5FF*", Flash = "FF2E63*", Cone = "0C111E" }, "COUPÉ" },
	[37] = { 6, 4.140, 6.757, 0.166, 1.188, 0.202, 6.757, 1, { Shell = "D99A1E", Metal = "3A3F4E", Glow = "EAF6FF*", Flash = "FF2E63*", Cone = "16130C" }, "TAXI" },
	[38] = { 6, 4.181, 6.809, 0.167, 1.193, 0.203, 6.809, 1, { Shell = "D3D9E2", Metal = "5C6678", Glow = "2F7BFF*", Flash = "FF2E63*", Cone = "0C1428" }, "PATROUILLE" },
	[39] = { 6, 4.222, 6.861, 0.169, 1.198, 0.204, 6.861, 1, { Shell = "101018", Metal = "E2E9F4", Glow = "FF3FD1*", Flash = "9D4DFF*", Cone = "2A0F30" }, "PROTOTYPE" },
	[40] = { 7, 5.240, 7.764, 2.306, 1.203, 0.236, 7.764, 1, { Shell = "262A3C", Metal = "A9B4C6", Glow = "00E5FF*", Flash = "FF8A1F*", Cone = "3E4562" }, "RÉCLAME" },
	[41] = { 7, 5.293, 7.826, 2.329, 1.208, 0.238, 7.826, 1, { Shell = "3A1420", Metal = "C8A8B0", Glow = "EAF6FF*", Flash = "FF2E63*", Cone = "5C2032" }, "DERNIÈRE HEURE" },
	[42] = { 7, 5.345, 7.889, 2.352, 1.214, 0.241, 7.889, 1, { Shell = "D8D4E4", Metal = "8A7FA6", Glow = "9D4DFF*", Flash = "FF3FD1*", Cone = "8E7FC0" }, "CROISIÈRE" },
	[43] = { 7, 5.397, 7.951, 2.375, 1.219, 0.243, 7.951, 1, { Shell = "D9A233", Metal = "FFE9A8", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "8E6414" }, "ZEPPELIN D'OR" },
	[44] = { 8, 6.700, 7.760, 4.690, 1.224, 0.301, 7.760, 1, { Shell = "262338", Metal = "B9C0D6", Glow = "FFC27A*", Flash = "FF3FD1*", Cone = "3B2A5E" }, "PAVILLON" },
	[45] = { 8, 6.750, 7.809, 4.725, 1.229, 0.304, 7.809, 1, { Shell = "1C2C4E", Metal = "A9C0E0", Glow = "EAF6FF*", Flash = "00E5FF*", Cone = "24508A" }, "MAISON BLEUE" },
	[46] = { 8, 6.800, 7.859, 4.760, 1.234, 0.306, 7.859, 1, { Shell = "E0D4C4", Metal = "FFFFFF", Glow = "1FFFC0*", Flash = "FF8A1F*", Cone = "B0502E" }, "MAISON DE PLAGE" },
	[47] = { 8, 6.850, 7.908, 4.795, 1.239, 0.308, 7.908, 1, { Shell = "14161D", Metal = "8791A3", Glow = "6BFF3A*", Flash = "9D4DFF*", Cone = "2A2140" }, "MAISON HANTÉE" },
	[48] = { 8, 6.901, 7.957, 4.830, 1.244, 0.311, 7.957, 1, { Shell = "D8D4E4", Metal = "FFFFFF", Glow = "FF3FD1*", Flash = "00E5FF*", Cone = "5A3A8E" }, "VILLA" },
	[49] = { 9, 8.565, 10.435, 6.338, 1.249, 0.385, 10.435, 1, { Shell = "2A1626", Metal = "D8B27A", Glow = "FF8A1F*", Flash = "FF3FD1*", Cone = "3A1F52" }, "PAGODE" },
	[50] = { 9, 8.629, 10.504, 6.386, 1.254, 0.388, 10.504, 1, { Shell = "12302A", Metal = "D8B27A", Glow = "1FFFC0*", Flash = "6BFF3A*", Cone = "1C5A4A" }, "PAGODE DE JADE" },
	[51] = { 9, 8.694, 10.572, 6.433, 1.259, 0.391, 10.572, 1, { Shell = "D3E2F0", Metal = "F4F8FF", Glow = "00E5FF*", Flash = "2F7BFF*", Cone = "4A7AB0" }, "PAGODE DE GLACE" },
	[52] = { 9, 8.758, 10.641, 6.481, 1.264, 0.394, 10.641, 1, { Shell = "0E1030", Metal = "C9B8FF", Glow = "EAF6FF*", Flash = "9D4DFF*", Cone = "2A2A78" }, "PAGODE CÉLESTE" },
	[53] = { 9, 8.822, 10.710, 6.528, 1.269, 0.397, 10.710, 1, { Shell = "3A0C18", Metal = "FFE9A8", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "D9A233" }, "PAGODE D'OR" },
	[54] = { 10, 10.950, 13.755, 6.351, 1.275, 0.493, 13.755, 1, { Shell = "1B1D26", Metal = "8791A3", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "2E3240" }, "RUELLE" },
	[55] = { 10, 11.033, 13.848, 6.399, 1.280, 0.496, 13.848, 1, { Shell = "2E1F2A", Metal = "A89098", Glow = "FF8A1F*", Flash = "FF2E63*", Cone = "2E3240" }, "MARCHÉ DE NUIT" },
	[56] = { 10, 11.115, 13.941, 6.447, 1.285, 0.500, 13.941, 1, { Shell = "3A4150", Metal = "C9D0DC", Glow = "1FFFC0*", Flash = "EAF6FF*", Cone = "2E3240" }, "PORT SPATIAL" },
	[57] = { 10, 11.197, 14.034, 6.494, 1.290, 0.504, 14.034, 1, { Shell = "141C33", Metal = "A9C0E0", Glow = "2F7BFF*", Flash = "00E5FF*", Cone = "2E3240" }, "CENTRE D'AFFAIRES" },
	[58] = { 10, 11.279, 14.128, 6.542, 1.295, 0.508, 14.128, 1, { Shell = "D8D4E4", Metal = "FFFFFF", Glow = "FF3FD1*", Flash = "9D4DFF*", Cone = "2E3240" }, "VILLE HAUTE" },
	[59] = { 11, 22.000, 0.000, 18.760, 1.300, 0.221, 4.290, 1, { Shell = "1C1440", Metal = "E0C8FF", Glow = "00E5FF*", Flash = "FF3FD1*", Cone = "4B1F7A" }, "PLANÈTE NÉON" },
}
local STEP = 0.37
-- stylua: ignore end
-- </données>

local GALLERY = CFrame.new(900, 0, 0) -- à côté de l'arène
local FEET = 2.4 -- studs entre la barre et les semelles en bas du curl, à taille 1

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
local missing = {}
for name in PARTS do
	if not sources:FindFirstChild(name) then
		table.insert(missing, name)
	end
end
table.sort(missing)
assert(
	#missing == 0,
	`{#missing} maillages manquent (importer le FBX) : ` .. table.concat(missing, ", ", 1, math.min(#missing, 8))
)
local function source(name: string): MeshPart
	return (sources :: any)[name]
end
-- Dans le fichier, les formes se suivent vers la gauche du joueur (-X) : sinon l'import a tout retourné.
local TURN = if source("NeonSquat_R11Shell").Position.X < source("NeonSquat_R00Shell").Position.X
	then CFrame.identity
	else CFrame.Angles(0, math.pi, 0)

-- Montés à part, puis échangés avec les anciens à la fin : une erreur ne fait rien perdre.
local folder, preview = Instance.new("Folder"), Instance.new("Folder")
folder.Name, preview.Name = "Neon", "Neon"

local function off(p: BasePart)
	p.Anchored, p.Massless, p.CanCollide, p.CanTouch, p.CanQuery = true, true, false, false, false
end

local function build(tier: number, at: CFrame): Model
	local shape, r, gap, up, body, thick, stop, plates, colors = table.unpack(TIERS[tier])
	local model = Instance.new("Model")
	model.Name = "T" .. tier
	local function add(p: BasePart, name: string, color: string, size: Vector3, place: CFrame)
		local hex = colors[color]
		p.Name, p.Size, p.CFrame = name, size, at * place
		p.Color = Color3.fromHex(hex:sub(1, 6))
		p.Material = if hex:sub(7) == "*"
			then Enum.Material.Neon
			elseif color == "Metal" then Enum.Material.Metal
			else Enum.Material.SmoothPlastic
		off(p)
		p.Parent = model
	end
	local function mesh(group: string, scale: number, place: Vector3)
		for color in colors do
			local d = PARTS[group .. color]
			if not d then
				continue
			end
			local size = Vector3.new(d[1], d[2], d[3])
			local s = source(group .. color)
			local ratio = s.Size / size -- l'import grossit tout d'un même facteur : sinon le maillage est tourné ou périmé
			assert((ratio / ratio.X - Vector3.one).Magnitude < 0.03, `proportions : {s.Name} {ratio}`)
			local m = s:Clone()
			m:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
			m.CollisionFidelity = Enum.CollisionFidelity.Box
			add(m, color, color, size * scale, CFrame.new(place + Vector3.new(d[4], d[5], d[6]) * scale) * TURN)
		end
	end
	local function rod(name: string, color: string, from: number, to: number, radius: number)
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder -- son axe est X
		add(p, name, color, Vector3.new(math.abs(to - from), radius * 2, radius * 2), CFrame.new((from + to) / 2, 0, 0))
	end

	local grip = Instance.new("Part")
	add(grip, "Grip", "Metal", Vector3.one * 0.2, CFrame.identity)
	grip.Transparency, grip.CastShadow = 1, false
	model.PrimaryPart = grip

	rod("Barre", "Metal", -2.1 * body, 2.1 * body, 0.12 * body)
	for _, e in { -1, 1 } do
		rod("Manchon", "Metal", e * 2 * body, e * stop, thick)
		rod("Bague", "Glow", e * 2.02 * body, e * 2.12 * body, thick * 1.5)
	end
	if shape == 11 then
		mesh("NeonSquat_R11", r, Vector3.new(0, up, 0))
		mesh("NeonSquat_Berceau", 1, Vector3.zero)
	else
		for i = 0, plates - 1 do
			local x = gap + STEP * r * i
			mesh(string.format("NeonSquat_R%02d", shape), r, Vector3.new(x, up, 0))
			mesh(string.format("NeonSquat_L%02d", shape), r, Vector3.new(-x, up, 0))
		end
		if shape == 10 then
			mesh("NeonSquat_Pont", r, Vector3.zero)
		end
	end
	return model
end

-- Bonhomme debout, barre devant les cuisses (bas du curl), à sa taille du palier (Controllers/ExerciseGear.size) ; numéro et nom sous ses pieds.
local function dummy(at: CFrame, size: number, label: string)
	local function block(s: Vector3, place: CFrame)
		local p = Instance.new("Part")
		p.Size, p.CFrame, p.Color = s, at * place, Color3.fromHex("F2811D")
		off(p)
		p.Parent = preview
		return p
	end
	block(Vector3.new(2, 2, 1) * size, CFrame.new(0, 0.6 * size, 0.72 * size))
	block(Vector3.one * 1.2 * size, CFrame.new(0, 2.22 * size, 0.67 * size))
	for _, s in { -1, 1 } do
		block(Vector3.new(0.92, 2, 0.96) * size, CFrame.new(s * 0.56 * size, -1.4 * size, 0.72 * size))
		local shoulder, elbow, hand =
			Vector3.new(s * 1.4, 1.45, 0.72), Vector3.new(s * 1.45, 0.45, 0.67), Vector3.new(s * 1.5, 0, 0)
		for _, bone in { { shoulder, elbow }, { elbow, hand } } do
			local a, b = bone[1] * size, bone[2] * size
			block(Vector3.new(0.7 * size, 0.7 * size, (b - a).Magnitude), CFrame.lookAt((a + b) / 2, b))
		end
	end
	local post = block(Vector3.one * 0.2, CFrame.new(0, -FEET * size - 0.2, 4))
	post.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size, gui.AlwaysOnTop = UDim2.fromOffset(220, 26), true
	local text = Instance.new("TextLabel")
	text.Size, text.BackgroundTransparency = UDim2.fromScale(1, 1), 1
	text.Text, text.Font, text.TextScaled = label, Enum.Font.GothamBlack, true
	text.TextColor3, text.TextStrokeTransparency = Color3.new(1, 1, 1), 0
	text.Parent = gui
	gui.Parent = post
end

-- Une rangée par dizaine, les plus gros au fond.
for first = 0, 50, 10 do
	local models, wide = {}, 0
	for tier = first, first + 9 do
		models[tier] = build(tier, CFrame.identity)
		wide += models[tier]:GetExtentsSize().X + 6
	end
	local x = -wide / 2
	for tier = first, first + 9 do
		local body, model = TIERS[tier][5], models[tier]
		local half = model:GetExtentsSize().X / 2 + 3
		x += half
		local at = GALLERY * CFrame.new(x, FEET * body, -first * 7)
		model:PivotTo(at)
		model.Parent = folder
		dummy(at, body, `{tier + 1}. {TIERS[tier][10]}`)
		x += half
	end
	task.wait()
end

-- Contrôle du contrat : 60 modèles, réglages, rien plus bas que les disques d'origine, mains et tête dégagées.
for tier = 0, 59 do
	local model, body = folder["T" .. tier] :: Model, TIERS[tier][5]
	local grip = model.PrimaryPart :: BasePart
	local low, near = math.huge, math.huge
	for _, p in model:GetChildren() do
		assert(
			p:IsA("BasePart") and p.Anchored and not (p.CanCollide or p.CanTouch or p.CanQuery),
			"réglage : " .. p:GetFullName()
		)
		if p:IsA("MeshPart") then
			local c = grip.CFrame:PointToObjectSpace(p.Position)
			low = math.min(low, c.Y - p.Size.Y / 2)
			if c.Y - p.Size.Y / 2 < 1.4 * body then -- au-dessus de la tête, il peut passer au milieu (pont, planète)
				near = math.min(near, math.abs(c.X) - p.Size.X / 2)
			end
		end
	end
	assert(grip.Name == "Grip" and low > -(2.2 + 3.8 * tier / 59) / 2 - 0.12, `trop bas : {model.Name} {low}`)
	assert(near > 2.15 * body or tier == 59, `mains gênées : {model.Name} {near}`)
end
for name, made in { TrainingExport = folder, TrainingApercu = preview } do -- partagés avec les autres arènes
	local parent = workspace:FindFirstChild(name) or Instance.new("Folder")
	parent.Name = name
	parent.Parent = workspace
	local old = parent:FindFirstChild("Neon")
	if old then
		old:Destroy()
	end
	made.Parent = parent
end
local last = folder:FindFirstChild("T59") :: Model
print(`Neon : {#folder:GetChildren()} paliers montés, dernier {last:GetExtentsSize()}`)
