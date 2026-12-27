-- À lancer dans Studio (barre de commande, ou module), après File › Import 3D des six blender/halteres_<n>.fbx (créateur :
-- le groupe). Haltères de l'arène libre du Stade (#224).
-- Monte les 60 paliers dans Workspace.TrainingExport.Sport (Models T0 à T59) : le PrimaryPart « Grip » est au milieu des
-- deux mains, X le long de la barre vers la droite du joueur, Y vers le haut, l'avant du joueur vers -Z ; le beau côté des
-- poids regarde +Z, vers la caméra qui est dans son dos. Des bonshommes orange et des numéros (Workspace.TrainingApercu,
-- à ne pas exporter) donnent l'échelle. Ensuite : clic droit sur le dossier Sport › Save to File ›
-- assets/Training/Sport.rbxm. Relançable. Dans une copie locale, jamais dans « Partie ».
local ServerStorage = game:GetService("ServerStorage")

-- Écrit par halteres.py --fbx, ne pas modifier à la main.
-- PARTS : maillage -> taille (x, y, z), puis hauteur et profondeur de son centre depuis Grip (studs).
-- TIERS : palier -> nom, couleurs (« * » : Neon, « + » : métal, « ~ » : verre).
-- <données>
-- stylua: ignore start
local PARTS: { [string]: { number } } = {
	Sport_T0Bark = { 8.031, 1.559, 1.168, 0.163, 0.012 },
	Sport_T0Leaf = { 7.507, 0.391, 0.143, 0.919, 0.365 },
	Sport_T0Wood = { 8.235, 1.477, 1.022, 0.214, -0.000 },
	Sport_T1Dark = { 9.568, 1.110, 0.991, 0.187, 0.032 },
	Sport_T1Rock = { 8.060, 1.193, 1.119, 0.000, 0.009 },
	Sport_T1Rope = { 8.381, 1.028, 1.028, 0.000, -0.000 },
	Sport_T2Dark = { 9.300, 1.452, 0.472, 0.305, -0.000 },
	Sport_T2Iron = { 8.752, 1.097, 0.589, 0.239, -0.000 },
	Sport_T2Rust = { 8.323, 1.362, 0.437, -0.004, -0.000 },
	Sport_T3Iron = { 8.590, 2.080, 1.480, 0.288, -0.000 },
	Sport_T3Light = { 7.929, 0.842, 1.458, -0.075, -0.000 },
	Sport_T3Red = { 8.419, 1.072, 1.518, 0.218, -0.000 },
	Sport_T4Dark = { 7.739, 1.359, 1.356, 0.273, -0.000 },
	Sport_T4Paint = { 8.655, 1.110, 1.302, 1.133, -0.000 },
	Sport_T4Steel = { 8.704, 1.627, 1.245, 0.000, -0.000 },
	Sport_T5Copper = { 8.332, 2.275, 1.292, 0.475, -0.000 },
	Sport_T5Dark = { 9.097, 1.563, 1.563, 0.000, -0.000 },
	Sport_T5Deep = { 7.997, 1.387, 1.352, 0.000, -0.000 },
	Sport_T6Bronze = { 9.464, 1.651, 1.752, 0.114, -0.000 },
	Sport_T6Dark = { 8.042, 1.296, 1.598, -0.330, -0.000 },
	Sport_T6Light = { 9.701, 2.243, 1.986, 0.331, -0.000 },
	Sport_T7Chrome = { 10.363, 2.466, 1.308, 0.504, -0.000 },
	Sport_T7Dark = { 10.238, 2.015, 0.828, 0.670, -0.007 },
	Sport_T7Red = { 8.204, 0.277, 1.137, 0.503, -0.000 },
	Sport_T8Blue = { 8.387, 1.348, 1.331, 0.000, -0.000 },
	Sport_T8Shade = { 9.917, 1.036, 1.036, 0.000, -0.000 },
	Sport_T8Silver = { 11.264, 2.072, 2.072, 0.000, -0.000 },
	Sport_T9Deep = { 9.219, 2.513, 1.546, 0.309, -0.000 },
	Sport_T9Gold = { 10.706, 2.416, 1.546, 0.261, -0.000 },
	Sport_T9Shine = { 9.853, 0.812, 0.083, 1.450, 0.209 },
	Sport_T10Gold = { 10.210, 1.785, 1.654, 0.126, -0.000 },
	Sport_T10Marble = { 10.662, 2.501, 1.714, 0.242, -0.000 },
	Sport_T10Shade = { 10.426, 0.736, 1.553, 0.973, -0.000 },
	Sport_T11Cyan = { 10.068, 1.438, 0.691, 0.081, -0.099 },
	Sport_T11Dark = { 11.320, 2.621, 0.734, 0.138, -0.000 },
	Sport_T11Pink = { 11.068, 2.391, 0.715, 0.132, -0.099 },
	Sport_T12Pink = { 11.614, 2.067, 2.100, 0.000, -0.000 },
	Sport_T12White = { 11.476, 2.051, 2.051, 0.000, -0.000 },
	Sport_T12Wrap = { 13.107, 1.737, 1.710, 0.000, 0.027 },
	Sport_T13Gem = { 10.129, 2.379, 1.538, 0.000, -0.000 },
	Sport_T13Gold = { 10.829, 2.770, 1.357, 0.087, -0.000 },
	Sport_T13Shine = { 8.955, 2.517, 1.663, 0.664, -0.000 },
	Sport_T14Gem = { 10.348, 2.907, 1.744, 0.161, -0.000 },
	Sport_T14Shine = { 9.232, 3.113, 1.869, 0.962, -0.000 },
	Sport_T14Silver = { 11.371, 3.385, 1.628, 0.271, -0.000 },
	Sport_T15Light = { 11.302, 3.266, 1.530, 0.946, 0.155 },
	Sport_T15Rock = { 11.018, 2.592, 1.532, -0.033, -0.328 },
	Sport_T15Violet = { 11.188, 2.322, 1.516, 0.610, 0.227 },
	Sport_T16Gem = { 11.965, 2.663, 2.002, 0.027, -0.000 },
	Sport_T16Gold = { 12.252, 3.614, 1.812, 0.301, -0.000 },
	Sport_T16Shine = { 10.455, 2.838, 2.145, 0.859, -0.000 },
	Sport_T17Bronze = { 13.449, 3.666, 1.997, 0.404, -0.000 },
	Sport_T17Gem = { 12.801, 3.205, 2.082, 0.291, -0.000 },
	Sport_T17Shine = { 11.133, 1.475, 2.231, 0.134, -0.000 },
	Sport_T18Deep = { 12.761, 2.774, 3.379, -0.007, -0.000 },
	Sport_T18Gem = { 12.761, 2.774, 3.379, -0.007, -0.000 },
	Sport_T18Shine = { 14.366, 2.616, 3.379, 1.590, -0.000 },
	Sport_T18Silver = { 12.015, 2.182, 2.632, -0.080, -0.000 },
	Sport_T19Deep = { 12.597, 3.013, 1.121, 0.097, 0.238 },
	Sport_T19Gold = { 10.060, 0.916, 1.380, 0.000, 0.254 },
	Sport_T19Light = { 13.773, 3.636, 0.529, 1.139, -0.318 },
	Sport_T19Pink = { 11.879, 2.254, 0.901, 0.116, 0.425 },
	Sport_T20Blue = { 12.690, 1.599, 1.049, 0.334, -0.000 },
	Sport_T20Ice = { 15.628, 4.156, 0.545, 0.334, 0.000 },
	Sport_T20Snow = { 13.941, 2.777, 1.637, 0.334, -0.000 },
	Sport_T21Deep = { 12.650, 2.098, 2.478, -0.621, 0.021 },
	Sport_T21Ice = { 13.194, 3.771, 2.553, 0.223, 0.266 },
	Sport_T21Snow = { 12.970, 3.369, 1.739, 2.002, 0.344 },
	Sport_T22Deep = { 13.356, 3.801, 1.702, 0.450, -0.000 },
	Sport_T22Foam = { 14.573, 4.071, 2.185, 1.073, 0.004 },
	Sport_T22Water = { 12.688, 3.191, 1.998, 0.406, -0.000 },
	Sport_T23Deep = { 11.530, 2.774, 2.732, -0.194, -0.000 },
	Sport_T23Glow = { 15.486, 4.817, 1.916, 1.151, 0.985 },
	Sport_T23Skin = { 15.622, 5.033, 2.533, 1.138, 0.635 },
	Sport_T24Barrel = { 13.239, 3.418, 3.311, -0.072, -0.000 },
	Sport_T24Hoop = { 13.239, 1.342, 3.311, -0.072, -0.000 },
	Sport_T24Slime = { 13.808, 5.835, 3.852, 1.413, -0.048 },
	Sport_T25Dark = { 15.518, 4.039, 2.134, 0.363, -0.000 },
	Sport_T25Glow = { 17.254, 5.575, 1.489, 1.486, -0.000 },
	Sport_T25Yellow = { 16.024, 4.605, 1.737, 0.398, -0.000 },
	Sport_T26Coal = { 14.767, 1.286, 2.614, 1.361, 0.255 },
	Sport_T26Ember = { 14.869, 5.644, 3.653, 1.524, -0.000 },
	Sport_T26Iron = { 16.204, 4.137, 4.989, 0.131, -0.000 },
	Sport_T27Crust = { 15.543, 4.117, 4.702, 0.264, 0.029 },
	Sport_T27Iron = { 15.918, 4.743, 4.457, 0.402, -0.000 },
	Sport_T27Lava = { 15.285, 6.470, 4.589, 1.538, 0.195 },
	Sport_T28Basalt = { 18.109, 5.896, 4.227, 0.946, 0.513 },
	Sport_T28Hot = { 16.205, 5.363, 2.687, 1.322, 1.026 },
	Sport_T28Magma = { 15.384, 3.712, 3.843, 0.182, -0.000 },
	Sport_T29Lava = { 15.588, 6.109, 4.453, 1.381, 0.316 },
	Sport_T29Rock = { 15.431, 3.915, 4.602, -0.042, 0.098 },
	Sport_T29Smoke = { 15.526, 3.527, 2.076, 4.681, -0.425 },
	Sport_T30Blue = { 16.285, 6.674, 1.750, 1.271, -0.000 },
	Sport_T30Bolt = { 18.885, 6.324, 2.508, 1.645, -0.000 },
	Sport_T30White = { 18.621, 6.728, 0.583, 1.903, 0.146 },
	Sport_T31Bolt = { 20.628, 6.749, 0.553, 1.276, 0.069 },
	Sport_T31Cloud = { 18.624, 3.579, 2.767, 1.154, 0.082 },
	Sport_T31Light = { 18.779, 3.448, 2.377, 2.646, -0.000 },
	Sport_T32Deep = { 19.860, 7.054, 6.036, 1.835, -0.000 },
	Sport_T32Rock = { 20.722, 5.118, 4.759, 1.332, 1.287 },
	Sport_T32Wind = { 20.915, 7.830, 6.957, 1.784, -0.141 },
	Sport_T33Pink = { 23.150, 8.312, 5.081, 2.560, -0.010 },
	Sport_T33Ring = { 18.366, 5.972, 5.383, 0.823, -0.000 },
	Sport_T33White = { 14.204, 1.810, 1.810, 0.823, -0.000 },
	Sport_T34Black = { 17.944, 2.752, 4.152, -0.819, -0.000 },
	Sport_T34Gold = { 20.920, 8.419, 6.792, 2.473, -0.055 },
	Sport_T34Red = { 20.691, 5.569, 6.618, 1.179, -0.033 },
	Sport_T35Glow = { 23.547, 7.866, 2.560, 2.801, -0.000 },
	Sport_T35Hull = { 23.843, 8.847, 2.446, 2.196, -0.000 },
	Sport_T35Sail = { 18.740, 4.566, 0.341, 3.481, 0.171 },
	Sport_T36Blade = { 26.575, 8.759, 1.289, 2.120, -0.059 },
	Sport_T36Dark = { 20.028, 6.052, 4.147, 1.332, -0.025 },
	Sport_T36Soul = { 19.721, 5.950, 2.956, 2.558, -0.000 },
	Sport_T37Curse = { 20.255, 5.848, 7.520, 0.917, 0.836 },
	Sport_T37Dark = { 20.558, 6.440, 6.549, 0.929, -0.081 },
	Sport_T37Iron = { 25.589, 9.668, 8.862, 2.717, -0.000 },
	Sport_T37Lock = { 17.038, 3.635, 1.023, 1.346, 4.021 },
	Sport_T38Glow = { 26.457, 9.176, 6.236, 3.162, 0.009 },
	Sport_T38Horn = { 18.569, 9.338, 2.391, 4.020, 0.167 },
	Sport_T38Skin = { 25.080, 5.739, 5.739, 0.546, -0.000 },
	Sport_T39Hell = { 19.272, 11.526, 1.619, 4.008, 0.000 },
	Sport_T39Hot = { 18.359, 9.655, 1.826, 3.406, 0.289 },
	Sport_T39Iron = { 18.747, 6.278, 2.039, 1.718, 0.016 },
	Sport_T39Stone = { 22.030, 9.119, 4.208, 2.203, 0.267 },
	Sport_T40Horn = { 20.578, 10.922, 7.069, 3.073, -0.229 },
	Sport_T40Pearl = { 21.961, 5.962, 5.962, 1.422, -0.000 },
	Sport_T40Scale = { 24.676, 11.842, 7.004, 3.643, -0.219 },
	Sport_T40Web = { 24.010, 7.340, 0.191, 5.651, -0.798 },
	Sport_T41Fire = { 22.037, 4.166, 5.718, 1.067, -0.001 },
	Sport_T41Gold = { 30.509, 10.618, 3.849, 3.279, 0.879 },
	Sport_T41Shell = { 24.375, 6.242, 5.797, 0.701, -0.000 },
	Sport_T41Web = { 30.117, 6.076, 0.341, 5.336, -0.455 },
	Sport_T42Gold = { 24.694, 10.593, 4.281, 3.429, -0.000 },
	Sport_T42Orange = { 23.738, 9.613, 0.696, 3.330, -0.087 },
	Sport_T42Red = { 28.022, 12.990, 4.869, 4.043, -0.000 },
	Sport_T43Dark = { 19.812, 9.142, 7.143, 3.078, -0.000 },
	Sport_T43Rune = { 20.157, 5.175, 5.520, 3.035, -0.000 },
	Sport_T43Steel = { 29.213, 13.713, 6.900, 4.372, -0.000 },
	Sport_T44Gold = { 26.228, 9.053, 3.846, 3.751, 0.302 },
	Sport_T44Light = { 24.188, 3.689, 0.242, 2.405, 0.121 },
	Sport_T44Shade = { 34.146, 9.790, 1.300, 3.864, -0.605 },
	Sport_T44White = { 31.073, 8.878, 3.927, 1.922, -0.156 },
	Sport_T45Gold = { 32.838, 14.081, 2.806, 4.492, -0.000 },
	Sport_T45Light = { 29.048, 10.752, 4.343, 3.019, -0.000 },
	Sport_T45White = { 23.095, 6.314, 3.408, 2.262, -0.000 },
	Sport_T46Moon = { 34.843, 14.513, 4.706, 4.675, -0.000 },
	Sport_T46Shade = { 22.200, 10.432, 4.816, 3.625, -0.000 },
	Sport_T46Star = { 38.595, 10.471, 2.118, 6.904, -0.000 },
	Sport_T47Dark = { 32.125, 7.396, 11.963, 2.770, -0.006 },
	Sport_T47Ice = { 28.429, 1.379, 6.777, 8.006, -0.000 },
	Sport_T47Metal = { 39.004, 14.976, 2.700, 5.029, 0.555 },
	Sport_T47Rust = { 32.431, 11.033, 10.953, 2.903, -0.000 },
	Sport_T48Brown = { 42.655, 7.296, 16.804, 2.595, -0.000 },
	Sport_T48Ring = { 45.876, 8.747, 20.124, 2.595, -0.000 },
	Sport_T48Sand = { 45.230, 14.155, 10.402, 4.432, 0.001 },
	Sport_T48Tan = { 37.039, 9.878, 10.570, 2.542, -0.000 },
	Sport_T49Blue = { 40.644, 16.113, 7.230, 7.069, -1.488 },
	Sport_T49Cyan = { 35.865, 14.432, 4.267, 4.538, 0.515 },
	Sport_T49Ice = { 23.732, 8.228, 7.436, 1.811, -0.005 },
	Sport_T50Core = { 35.786, 12.854, 8.789, 6.270, -0.000 },
	Sport_T50Fire = { 40.536, 17.960, 1.644, 6.270, -0.759 },
	Sport_T50Metal = { 19.647, 1.885, 1.792, 0.000, -0.000 },
	Sport_T51Corona = { 45.322, 17.265, 0.892, 5.890, -0.765 },
	Sport_T51Hot = { 41.754, 14.878, 3.943, 5.300, 0.970 },
	Sport_T51Metal = { 15.287, 11.266, 1.772, 3.417, -0.000 },
	Sport_T51Void = { 32.384, 9.429, 9.360, 3.374, -0.000 },
	Sport_T52Core = { 49.749, 21.792, 6.626, 8.121, 0.221 },
	Sport_T52Fire = { 42.453, 17.051, 17.541, 5.815, -0.615 },
	Sport_T52Pink = { 36.591, 12.296, 14.866, 4.794, -0.000 },
	Sport_T52Rock = { 46.970, 17.574, 2.297, 7.790, 0.052 },
	Sport_T53Blue = { 34.800, 13.306, 5.002, 4.612, 0.726 },
	Sport_T53Pink = { 34.604, 11.753, 5.950, 5.380, 1.373 },
	Sport_T53Purple = { 46.327, 18.336, 6.020, 6.361, -0.528 },
	Sport_T53Star = { 48.637, 17.816, 4.404, 9.768, 2.038 },
	Sport_T54Arm = { 47.579, 18.380, 8.869, 6.351, -3.420 },
	Sport_T54Base = { 46.808, 16.573, 8.274, 6.351, -3.170 },
	Sport_T54Blue = { 46.364, 16.543, 8.130, 6.351, -3.420 },
	Sport_T54Core = { 42.716, 18.383, 9.509, 6.795, -2.396 },
	Sport_T55Hot = { 46.825, 13.175, 15.076, 6.398, -0.000 },
	Sport_T55Metal = { 56.720, 17.934, 9.098, 6.454, 3.447 },
	Sport_T55Pink = { 48.488, 18.538, 17.413, 6.398, 0.092 },
	Sport_T55Violet = { 52.932, 17.296, 20.434, 6.398, -0.020 },
	Sport_T55Void = { 42.158, 10.907, 10.741, 6.398, -0.000 },
	Sport_T56Blue = { 43.822, 30.622, 17.030, 12.408, 0.466 },
	Sport_T56Deep = { 48.801, 15.850, 20.389, 8.252, -0.000 },
	Sport_T56Metal = { 25.130, 2.160, 2.054, 0.000, -0.000 },
	Sport_T56White = { 40.986, 24.726, 15.150, 12.645, 0.893 },
	Sport_T57Core = { 58.724, 15.795, 10.001, 5.325, 0.679 },
	Sport_T57Fire = { 49.178, 20.187, 19.524, 7.158, -0.598 },
	Sport_T57Shell = { 48.500, 20.053, 19.787, 7.370, -0.123 },
	Sport_T57World = { 56.077, 14.391, 4.212, 15.592, 0.878 },
	Sport_T58Frame = { 50.808, 26.243, 19.205, 11.353, 0.384 },
	Sport_T58Glass = { 40.583, 20.994, 11.697, 11.428, -0.000 },
	Sport_T58Gold = { 46.652, 26.184, 17.766, 11.353, -0.000 },
	Sport_T58Pink = { 50.650, 30.142, 22.040, 12.103, -0.000 },
	Sport_T58Sand = { 39.083, 16.196, 9.942, 9.179, -0.000 },
	Sport_T59Aura = { 93.053, 44.046, 2.863, 21.886, -1.321 },
	Sport_T59Blue = { 56.048, 27.749, 26.428, 16.601, -0.000 },
	Sport_T59Dark = { 76.609, 1.982, 26.507, -1.348, -0.000 },
	Sport_T59Fur = { 76.529, 17.508, 25.765, 5.754, -0.000 },
	Sport_T59Gold = { 79.761, 28.051, 29.659, 12.045, 0.000 },
	Sport_T59Green = { 76.529, 3.744, 3.242, 4.598, -0.000 },
	Sport_T59Hot = { 77.908, 31.713, 5.065, 15.720, -1.321 },
	Sport_T59Velvet = { 73.446, 16.627, 23.107, 11.040, -0.000 },
}
local TIERS: { [number]: { any } } = {
	[0] = { "BOIS", { Bark = "8A5A30", Leaf = "6CC24A", Wood = "E8B878" } },
	[1] = { "PIERRE", { Dark = "7C8094", Rock = "B4B8C8", Rope = "C08A4E" } },
	[2] = { "FER ROUILLÉ", { Dark = "6E3820", Iron = "9098A8+", Rust = "C8703A" } },
	[3] = { "FONTE", { Iron = "3C4056", Light = "A5ADC6", Red = "E2493B" } },
	[4] = { "ACIER", { Dark = "46507A", Paint = "FFC52E", Steel = "9FB0D8+" } },
	[5] = { "CUIVRE", { Copper = "E8834A+", Dark = "3E2A34", Deep = "A8492A+" } },
	[6] = { "BRONZE", { Bronze = "D98B3A+", Dark = "6E3F1C", Light = "FFC476+" } },
	[7] = { "CHROME", { Chrome = "E4EEFF+", Dark = "4C5B86", Red = "F0443A" } },
	[8] = { "ARGENT", { Blue = "4F7BFF", Shade = "8E9BC4+", Silver = "EDF1FF+" } },
	[9] = { "OR", { Deep = "F09A12+", Gold = "FFC92E+", Shine = "FFF3A8*" } },
	[10] = { "MARBRE", { Gold = "FFC02E+", Marble = "EADFCB", Shade = "BFA680" } },
	[11] = { "NÉON", { Cyan = "4FF3FF*", Dark = "2C1A4E", Pink = "FF3FD0*" } },
	[12] = { "BONBON", { Pink = "FF5FA8", White = "FFF2F8", Wrap = "FFB0DE" } },
	[13] = { "ÉMERAUDE", { Gem = "0FA85A", Gold = "FFC02E+", Shine = "4BEE94*" } },
	[14] = { "SAPHIR", { Gem = "1F55EA", Shine = "6FB4FF*", Silver = "E8EEFF+" } },
	[15] = { "AMÉTHYSTE", { Light = "D9A0FF*", Rock = "5B5670", Violet = "9A3FF0" } },
	[16] = { "RUBIS", { Gem = "D8123C", Gold = "FFC02E+", Shine = "FF7088*" } },
	[17] = { "TOPAZE", { Bronze = "C9803A+", Gem = "F58A0E", Shine = "FFE066*" } },
	[18] = { "DIAMANT", { Deep = "58CFE4", Gem = "A6F0FA", Shine = "F2FFFF*", Silver = "DCE6FA+" } },
	[19] = { "QUARTZ ROSE", { Deep = "E83F98", Gold = "FFC93D+", Light = "FFA8DC*", Pink = "FF7FC0" } },
	[20] = { "GIVRE", { Blue = "4E9BEA", Ice = "9ADCFF", Snow = "F6FDFF*" } },
	[21] = { "GLACIER", { Deep = "2C78DA", Ice = "6CC4F7", Snow = "F6FCFF" } },
	[22] = { "OCÉAN", { Deep = "1457C8", Foam = "F2FDFF", Water = "2FB4F0" } },
	[23] = { "ABYSSES", { Deep = "10163F", Glow = "4FF6FF*", Skin = "27359E" } },
	[24] = { "TOXIQUE", { Barrel = "4C4668", Hoop = "FFC52E", Slime = "B4F52A*" } },
	[25] = { "RADIOACTIF", { Dark = "2B2C33", Glow = "B9FF3A*", Yellow = "FFD21F" } },
	[26] = { "BRAISE", { Coal = "7A2A1C", Ember = "FF8A24*", Iron = "3C2C34" } },
	[27] = { "LAVE", { Crust = "3B2226", Iron = "70748A+", Lava = "FF7A12*" } },
	[28] = { "MAGMA", { Basalt = "35262E", Hot = "FFC63A*", Magma = "FF5A14*" } },
	[29] = { "VOLCAN", { Lava = "FF6A14*", Rock = "55302C", Smoke = "7A6A7C" } },
	[30] = { "FOUDRE", { Blue = "2F4FE8", Bolt = "FFE324*", White = "FFFDE0*" } },
	[31] = { "TEMPÊTE", { Bolt = "FFE75A*", Cloud = "4A5796", Light = "A9B8F2" } },
	[32] = { "OURAGAN", { Deep = "5A8FC4", Rock = "6A4A3A", Wind = "DDF4FF" } },
	[33] = { "PLASMA", { Pink = "FF5CF0*", Ring = "33206E", White = "FFE9FF*" } },
	[34] = { "SAMOURAÏ", { Black = "2A1A24", Gold = "FFC02E+", Red = "E2362E" } },
	[35] = { "FANTÔME", { Glow = "6FF7E4*", Hull = "2C5674", Sail = "E2FFFB" } },
	[36] = { "SPECTRE", { Blade = "D3E4EA+", Dark = "1E3440", Soul = "3FF5CF*" } },
	[37] = { "MAUDIT", { Curse = "B53CFF*", Dark = "2A1844", Iron = "77729C+", Lock = "FFC02E+" } },
	[38] = { "DÉMON", { Glow = "FF4A2A*", Horn = "2B1620", Skin = "7E0E22" } },
	[39] = { "ENFER", { Hell = "FF6A14*", Hot = "FFD03A*", Iron = "241218", Stone = "45161C" } },
	[40] = { "DRAGON", { Horn = "FFE3A0", Pearl = "FFA62B*", Scale = "17803F", Web = "7ACB3E" } },
	[41] = { "DRAGON D'OR", { Fire = "FF5A1E*", Gold = "FFC12E+", Shell = "A81B38", Web = "F08A1C" } },
	[42] = { "PHÉNIX", { Gold = "FFD63A*", Orange = "FF7E1C*", Red = "F0264E" } },
	[43] = { "TITAN", { Dark = "38426E", Rune = "58DCFF*", Steel = "C2CDF0+" } },
	[44] = { "ANGE", { Gold = "FFC22E+", Light = "FFF3C0*", Shade = "BFD0F7", White = "FFFFFF" } },
	[45] = { "DIVIN", { Gold = "FFBE2A+", Light = "FFF6C4*", White = "FFFFFF" } },
	[46] = { "LUNE", { Moon = "F4F2FF", Shade = "B4B8DC", Star = "FFDE5C*" } },
	[47] = { "MARS", { Dark = "8E2F1E", Ice = "FFF1E6", Metal = "54475C", Rust = "D9562E" } },
	[48] = { "SATURNE", { Brown = "8A5A48", Ring = "F7C987", Sand = "FFDF9A", Tan = "D98F4A" } },
	[49] = { "COMÈTE", { Blue = "2A5CFF*", Cyan = "5FE4FF*", Ice = "D8F8FF" } },
	[50] = { "SOLEIL", { Core = "FFD93A*", Fire = "FF7A12*", Metal = "7A3A1E" } },
	[51] = { "ÉCLIPSE", { Corona = "FF9A2E*", Hot = "FFF3D2*", Metal = "3A2036", Void = "000000*" } },
	[52] = { "SUPERNOVA", { Core = "FFF6D8*", Fire = "FF8A2A*", Pink = "F03A8C*", Rock = "5A2248" } },
	[53] = { "NÉBULEUSE", { Blue = "4FC3FF*", Pink = "FF7ACB", Purple = "5B3FD0", Star = "FFF6C8*" } },
	[54] = { "GALAXIE", { Arm = "C48CFF*", Base = "2B1F70", Blue = "4A63F5*", Core = "FFF3E0*" } },
	[55] = { "TROU NOIR", { Hot = "FFE8FF*", Metal = "3A2C63", Pink = "FF6BEB*", Violet = "6A2BE8*", Void = "000000*" } },
	[56] = { "TROU BLANC", { Blue = "5FA0FF*", Deep = "2E4FC8", Metal = "33406E", White = "FFFFFF*" } },
	[57] = { "BIG BANG", { Core = "FFF7C8*", Fire = "FF7A2E*", Shell = "6E1B58", World = "3FC8F0" } },
	[58] = { "INFINI", { Frame = "4A2A8C", Glass = "E9C4FF~", Gold = "FFC12E+", Pink = "FF4FA8*", Sand = "FF8A1C*" } },
	[59] = { "AURA SUPRÊME", { Aura = "8A3BFF*", Blue = "39B8FF*", Dark = "2A1A3C", Fur = "FFFFFF", Gold = "FFBE28+", Green = "35E07A*", Hot = "E88CFF*", Velvet = "C4163E" } },
}
-- stylua: ignore end
-- </données>

local FEET = 4 -- studs entre la barre et les semelles, à taille 1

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
	`{#missing} maillages manquent (importer tous les FBX) : ` .. table.concat(missing, ", ", 1, math.min(#missing, 8))
)

-- Montés à part, puis échangés avec les anciens à la fin : une erreur ne fait rien perdre.
local folder, preview = Instance.new("Folder"), Instance.new("Folder")
folder.Name, preview.Name = "Sport", "Sport"

local function part(size: Vector3, at: CFrame, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Size, p.CFrame, p.Color, p.Material = size, at, color, Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.Parent = parent
	return p
end

-- Bonhomme debout, barre sur la nuque, à sa taille du palier (Controllers/ExerciseGear.size) ; numéro et nom sous ses pieds.
local function dummy(at: CFrame, size: number, label: string)
	local orange = Color3.fromHex("F2811D")
	for _, b in
		{
			{ 0, -0.95, -0.68, 2, 1.9, 1 },
			{ 0, 0.68, -0.72, 1.15, 1.15, 1.15 },
			{ -0.52, -2.95, -0.68, 0.94, 2.1, 1 },
			{ 0.52, -2.95, -0.68, 0.94, 2.1, 1 },
		}
	do
		part(
			Vector3.new(b[4], b[5], b[6]) * size,
			at * CFrame.new(Vector3.new(b[1], b[2], b[3]) * size),
			orange,
			preview
		)
	end
	for _, s in { -1, 1 } do
		local shoulder, elbow, hand =
			Vector3.new(s * 1.4, -0.35, -0.6), Vector3.new(s * 1.85, -1.25, -0.5), Vector3.new(s * 1.62, 0.12, -0.02)
		for _, bone in { { shoulder, elbow }, { elbow, hand } } do
			local a, b = bone[1] * size, bone[2] * size
			part(
				Vector3.new(0.72 * size, 0.72 * size, (b - a).Magnitude + 0.3 * size),
				at * CFrame.lookAt((a + b) / 2, b),
				orange,
				preview
			)
		end
	end
	local post = part(Vector3.one * 0.2, at * CFrame.new(0, -FEET * size - 0.2, 4), orange, preview)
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

-- Une rangée par famille de dix, les plus gros au fond.
for first = 0, 50, 10 do
	-- Les paliers se suivent sur Y dans Blender : leur sens dans l'import dit s'il faut retourner les maillages.
	local function depth(tier: number): number
		for color in TIERS[tier][2] do
			return (sources :: any)[`Sport_T{tier}{color}`].Position.Z
		end
		error("palier vide")
	end
	local votes = 0 -- à la majorité : un palier réimporté seul arrive n'importe où
	for tier = first, first + 8 do
		votes += math.sign(depth(tier) - depth(tier + 1))
	end
	local turn = if votes > 0 then CFrame.identity else CFrame.Angles(0, math.pi, 0)

	local halves, x = {}, 0 -- demi-largeur de chaque haltère ; la rangée est centrée sur x = 0
	for tier = first, first + 9 do
		halves[tier] = 3
		for color in TIERS[tier][2] do
			halves[tier] = math.max(halves[tier], PARTS[`Sport_T{tier}{color}`][1] / 2 + 3)
		end
		x -= halves[tier]
	end
	for tier = first, first + 9 do
		local name, colors = TIERS[tier][1], TIERS[tier][2]
		local body = 1 + 0.3 * tier / 59
		x += halves[tier]
		local model = Instance.new("Model")
		model.Name = "T" .. tier
		local grip = part(Vector3.one * 0.2, CFrame.new(x, FEET * body, -first * 6), Color3.new(1, 1, 1), model)
		grip.Name, grip.Transparency, grip.CastShadow, grip.Massless = "Grip", 1, false, true
		model.PrimaryPart = grip

		local ref: MeshPart, refAt: Vector3, ratio: number
		for color, hex in colors do
			local d, s = PARTS[`Sport_T{tier}{color}`], (sources :: any)[`Sport_T{tier}{color}`] :: MeshPart
			local size, at = Vector3.new(d[1], d[2], d[3]), Vector3.new(0, d[4], d[5])
			local r = s.Size / size -- l'import grossit tout d'un même facteur : sinon le maillage est périmé
			assert((r / r.X - Vector3.one).Magnitude < 0.03, `proportions : {s.Name} {r}`)
			if ref then -- et les pièces d'un même haltère sont restées à leur place
				local moved = turn:VectorToWorldSpace(s.Position - ref.Position) / ratio - (at - refAt)
				assert(moved.Magnitude < 0.1 and math.abs(r.X / ratio - 1) < 0.03, `place : {s.Name} {moved}`)
			else
				ref, refAt, ratio = s, at, r.X
			end
			local m = s:Clone()
			m:ClearAllChildren() -- SurfaceAppearance de l'import : la Color doit rester la vraie couleur
			m.Name, m.Size, m.CFrame = color, size, grip.CFrame * CFrame.new(at) * turn
			local kind = hex:sub(7)
			m.Color = Color3.fromHex(hex:sub(1, 6))
			m.Material = if kind == "*" then Enum.Material.Neon else Enum.Material.SmoothPlastic
			m.Reflectance = if kind == "+" then 0.12 else 0
			m.Transparency = if kind == "~" then 0.7 else 0
			m.CollisionFidelity = Enum.CollisionFidelity.Box
			m.Anchored, m.Massless, m.CanCollide, m.CanTouch, m.CanQuery = true, true, false, false, false
			m.Parent = model
		end
		model.Parent = folder
		dummy(grip.CFrame, body, `{tier + 1}. {name}`)
		local line = Instance.new("Highlight") -- le contour du jeu, pour l'aperçu seulement
		line.FillTransparency, line.OutlineColor, line.DepthMode =
			1, Color3.fromHex("1b1030"), Enum.HighlightDepthMode.Occluded
		line.Adornee, line.Parent = model, preview
		x += halves[tier]
	end
	task.wait()
end

-- Contrôle du contrat : 60 modèles, rien plus bas que les disques d'origine, réglages.
for tier = 0, 59 do
	local model = folder["T" .. tier] :: Model
	local grip = model.PrimaryPart :: BasePart
	local low, count = math.huge, 0
	for _, p in model:GetChildren() do
		if p:IsA("MeshPart") then
			low = math.min(low, p.Position.Y - p.Size.Y / 2 - grip.Position.Y)
			count += 1
		end
	end
	assert(
		grip.Name == "Grip" and count >= 2 and low > -(2.2 + 3.8 * tier / 59) / 2 - 0.06,
		`contrat : {model.Name} {count} {low}`
	)
end
for name, made in { TrainingExport = folder, TrainingApercu = preview } do -- partagés avec les autres arènes
	local parent = workspace:FindFirstChild(name) or Instance.new("Folder")
	parent.Name = name
	parent.Parent = workspace
	local old = parent:FindFirstChild("Sport")
	if old then
		old:Destroy()
	end
	made.Parent = parent
end
print(
	`Sport : {#folder:GetChildren()} haltères montés, dernier {(folder:FindFirstChild("T59") :: Model):GetExtentsSize()}`
)
