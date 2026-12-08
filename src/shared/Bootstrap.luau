--!strict
-- Démarre tous les ModuleScripts d'un dossier en deux phases :
-- 1. init() de chaque module (synchrone : branchements, création des remotes). init() ne doit JAMAIS attendre
--    (pas de WaitForChild, task.wait…) : il bloquerait le démarrage de tout le jeu.
-- 2. start() de chaque module, une fois TOUS les init() terminés (boucles, logique longue)
-- Les modules sont triés par nom pour un ordre identique à chaque lancement.

export type Module = {
	init: ((self: any) -> ())?,
	start: ((self: any) -> ())?,
}

local Bootstrap = {}

-- Lance les deux phases sur une liste de modules déjà chargés.
-- `spawn` est remplaçable pour les tests (par défaut : task.spawn).
function Bootstrap.start(modules: { Module }, spawn: ((() -> ()) -> ())?)
	for _, module in modules do
		if module.init then
			module.init(module) -- module passé en self : `function M:init()` marche aussi
		end
	end

	local runStart: (() -> ()) -> () = spawn or function(fn)
		task.spawn(fn)
	end
	for _, module in modules do
		local start = module.start
		if start then
			runStart(function()
				start(module)
			end)
		end
	end
end

-- Charge les ModuleScripts d'un dossier (absent = rien à faire) puis les démarre.
function Bootstrap.run(folder: Instance?): { [string]: Module }
	local loaded: { [string]: Module } = {}
	if not folder then
		return loaded
	end

	local scripts = {}
	for _, child in folder:GetChildren() do
		if child:IsA("ModuleScript") then
			table.insert(scripts, child)
		end
	end
	table.sort(scripts, function(a, b)
		return a.Name < b.Name
	end)

	local modules: { Module } = {}
	for _, moduleScript in scripts do
		local result = (require :: any)(moduleScript)
		assert(type(result) == "table", `{moduleScript:GetFullName()} doit retourner une table`)
		local module = result :: Module
		loaded[moduleScript.Name] = module
		table.insert(modules, module)
	end

	Bootstrap.start(modules)
	return loaded
end

return Bootstrap
