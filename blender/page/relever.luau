-- À lancer dans Studio (Edit) sur une place qui contient Workspace.Arena et ServerStorage.Arenas : imprime toutes les pièces,
-- maillages, lampes et balles dans le journal, sans rien modifier. Puis : python blender/page/lire_releve.py <dossier>/arenes.json
local AssetService = game:GetService("AssetService")
local EncodingService = game:GetService("EncodingService")
local HttpService = game:GetService("HttpService")

local function r(x: number, k: number?): number
	local n = k or 1000
	return math.round(x * n) / n
end

local index, meshes = {}, {}
local function mesh(p: MeshPart): number
	if index[p.MeshId] then
		return index[p.MeshId]
	end
	local rec = { ms = { p.MeshSize.X, p.MeshSize.Y, p.MeshSize.Z }, v = {}, f = {} }
	local ok, e = pcall(AssetService.CreateEditableMeshAsync, AssetService, p.MeshContent)
	if ok then
		local place = {}
		for i, id in e:GetVertices() do
			place[id] = i - 1
			local q = e:GetPosition(id)
			for _, x in { q.X, q.Y, q.Z } do
				table.insert(rec.v, r(x, 10000))
			end
		end
		for _, face in e:GetFaces() do
			for _, id in e:GetFaceVertices(face) do
				table.insert(rec.f, place[id])
			end
		end
		e:Destroy()
	else
		warn("maillage illisible", p:GetFullName(), e)
	end
	table.insert(meshes, rec)
	index[p.MeshId] = #meshes - 1
	return index[p.MeshId]
end

local function part(d: BasePart, root: Instance)
	local c = { d.CFrame:GetComponents() }
	for i = 1, 12 do
		c[i] = r(c[i], if i <= 3 then 1000 else 10000)
	end
	local kind, m = d.ClassName, -1
	if d:IsA("MeshPart") then
		kind, m = "M", mesh(d)
	elseif d:IsA("Part") then
		kind = d.Shape.Name
	end
	local path = d:GetFullName():sub(#root:GetFullName() + 2)
	local size = { r(d.Size.X), r(d.Size.Y), r(d.Size.Z) }
	return { path, kind, size, c, d.Color:ToHex(), d.Material.Name, r(d.Transparency), m }
end

local data = { arenas = {}, assets = {}, lights = {} }
local roots = { [workspace.Arena:GetAttribute("Theme") or "Sport"] = workspace.Arena }
for _, c in game.ServerStorage.Arenas:GetChildren() do
	roots[c.Name] = c
end
for name, root in roots do
	local parts, lights = {}, {}
	for i, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(parts, part(d, root))
		elseif d:IsA("Light") and d.Parent and (d.Parent:IsA("BasePart") or d.Parent:IsA("Attachment")) then
			local cf = if d.Parent:IsA("Attachment") then d.Parent.WorldCFrame else d.Parent.CFrame
			local l = cf.LookVector
			table.insert(lights, {
				d.ClassName,
				r(cf.X),
				r(cf.Y),
				r(cf.Z),
				d.Color:ToHex(),
				d.Brightness,
				d.Range,
				r(l.X),
				r(l.Y),
				r(l.Z),
			})
		end
		if i % 400 == 0 then
			task.wait()
		end
	end
	data.arenas[name], data.lights[name] = parts, lights
end
local assets = game.ReplicatedStorage.Assets
for _, d in assets:GetDescendants() do
	if d:IsA("BasePart") then
		table.insert(data.assets, part(d, assets))
	end
end
data.meshes = meshes

local text = buffer.tostring(EncodingService:Base64Encode(buffer.fromstring(HttpService:JSONEncode(data))))
local mark, k = "PAGEJEU" .. DateTime.now().UnixTimestamp, 0
for i = 1, #text, 850 do
	k += 1
	print(("%s|%05d|%s"):format(mark, k, text:sub(i, i + 849)))
	if k % 60 == 0 then
		task.wait()
	end
end
print(("%sFIN|%d|%d"):format(mark, k, #text))
