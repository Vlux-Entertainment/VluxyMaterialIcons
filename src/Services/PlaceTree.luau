--!strict

--[=[
	The Folders page's view of the place: only folders and models, scanned lazily when a node opens.
	Scans run one at a time on an 8 ms budget per frame and are cached per node; only roots with an
	open node listen for changes, and the tree never writes to the place.

	@class PlaceTree
]=]

local FolderTint = require("./FolderTint")
local Tree = require("../Pure/Tree")
local vide = require("../Packages/vide")

export type Node = Tree.Node<Instance>

--[=[
	@interface PlaceTree
	@within PlaceTree
	.Roots { Node } -- the services FolderTint sweeps, in its order; missing ones are left out
	.Expanded { [Instance]: boolean } -- the open nodes, for Tree.Flatten; read it, do not write it
	.Version () -> number -- a vide source that changes when the UI should flatten and redraw again
	.Get (instance: Instance) -> Node? -- the cached node, if the tree has found it
	.Expand (instance: Instance) -> () -- opens a found node and scans its children if needed
	.Collapse (instance: Instance) -> () -- closes it; a root with nothing open stops listening and forgets its cache
	.Invalidate (instance: Instance) -> () -- rescans the nearest scanned node above it, as after a rename
	.Destroy () -> ()
]=]
export type PlaceTree = {
	Roots: { Node },
	Expanded: { [Instance]: boolean },
	Version: () -> number,
	Get: (Instance) -> Node?,
	Expand: (Instance) -> (),
	Collapse: (Instance) -> (),
	Invalidate: (Instance) -> (),
	Destroy: () -> (),
}

local YIELD_BUDGET = 0.008

local PlaceTree = {}

--[[
	@param instance Instance
	@return boolean -- whether the tree shows it as a row
]]
local function shown(instance: Instance): boolean
	return instance:IsA("Folder") or instance:IsA("Model")
end

--[=[
	@return PlaceTree -- an empty tree of the place's roots; nothing is scanned until a node opens
]=]
function PlaceTree.new(): PlaceTree
	local nodes: { [Instance]: Node } = {}
	local owner: { [Instance]: Instance } = {}
	-- the scanned node each shown instance was listed under, found again after its Parent is gone
	local listedIn: { [Instance]: Node } = {}
	local roots: { Node } = {}
	local expanded: { [Instance]: boolean } = {}
	local openCount: { [Instance]: number } = {}
	local listeners: { [Instance]: { RBXScriptConnection } } = {}
	local queue: { Node } = {}
	local queued: { [Node]: boolean } = {}
	local version = vide.source(0)
	local count = 0
	local changed = false
	local running = false
	local destroyed = false
	local last = os.clock()

	for _, name in FolderTint.Roots do
		local service = (game :: any):FindService(name) :: Instance?

		if service then
			local node: Node = { Key = service, Path = {}, Children = nil }

			nodes[service] = node
			owner[service] = service
			table.insert(roots, node)
		end
	end

	--[[ Tells the UI to redraw, if a scan finished since it last did. ]]
	local function bump()
		if changed and not destroyed then
			changed = false
			count += 1
			version(count)
		end
	end

	--[[ Yields to the next frame once this frame's budget is spent, redrawing first. ]]
	local function step()
		if os.clock() - last > YIELD_BUDGET then
			bump()
			task.wait()
			last = os.clock()
		end
	end

	--[[
		@param parent Instance
		@param path { Instance } -- the hidden instances walked through so far
		@param root Instance
		@param into { Node } -- filled with the shown children, stopping at each one
	]]
	local function collect(parent: Instance, path: { Instance }, root: Instance, into: { Node })
		for _, child in parent:GetChildren() do
			if destroyed then
				return
			end

			if shown(child) then
				-- an empty one counts as scanned, so it shows no arrow; `mark` rescans it if a child arrives
				local node: Node = nodes[child]
					or {
						Key = child,
						Path = {},
						Children = if child:FindFirstChildWhichIsA("Instance") == nil then {} else nil,
					}

				node.Path = table.clone(path)
				nodes[child] = node
				owner[child] = root
				table.insert(into, node)
			else
				table.insert(path, child)
				collect(child, path, root, into)
				table.remove(path)
			end

			step()
		end
	end

	--[[ Scans the queued nodes one by one, starting a frame late so a burst of changes is one pass. ]]
	local function work()
		task.wait()
		last = os.clock()

		while #queue > 0 and not destroyed do
			local node = table.remove(queue, 1) :: Node
			local root = owner[node.Key]

			queued[node] = nil

			if nodes[node.Key] == node and root and listeners[root] then
				local children: { Node } = {}

				collect(node.Key, {}, root, children)

				-- the scan yielded, so the node or its root may have gone meanwhile
				if destroyed or nodes[node.Key] ~= node or not listeners[root] then
					continue
				end

				for index = #children, 1, -1 do
					local key = children[index].Key

					if not key:IsDescendantOf(node.Key) then
						nodes[key] = nil
						owner[key] = nil
						listedIn[key] = nil
						table.remove(children, index)
					end
				end

				for _, child in children do
					listedIn[child.Key] = node
				end

				node.Children = children
				changed = true
			end
		end

		running = false
		bump()
	end

	--[[
		@param node Node
		Queues a scan of its children, once, and starts the worker if it is idle.
	]]
	local function enqueue(node: Node)
		if queued[node] or destroyed then
			return
		end

		queued[node] = true
		table.insert(queue, node)

		if not running then
			running = true
			task.spawn(work)
		end
	end

	--[[
		@param instance Instance
		Rescans the nearest scanned node above it; an unscanned one is scanned when it opens anyway.
	]]
	local function mark(instance: Instance)
		local at = instance.Parent

		while at do
			local node = nodes[at]

			if node then
				if node.Children then
					enqueue(node)
				end

				return
			end

			at = at.Parent
		end
	end

	--[[
		@param root Instance
		Stops listening under the root and forgets everything cached under it.
	]]
	local function drop(root: Instance)
		local connections = listeners[root]

		if connections then
			for _, connection in connections do
				connection:Disconnect()
			end
		end

		listeners[root] = nil
		openCount[root] = nil

		for key, at in owner do
			if at == root and key ~= root then
				nodes[key] = nil
				owner[key] = nil
				listedIn[key] = nil
				expanded[key] = nil
			end
		end

		local rootNode = nodes[root]

		if rootNode then
			rootNode.Children = nil
		end

		expanded[root] = nil
	end

	--[[
		@param instance Instance
		@param root Instance
		Closes an open node; the root's last one going stops the root's listeners.
	]]
	local function close(instance: Instance, root: Instance)
		if not expanded[instance] then
			return
		end

		expanded[instance] = nil
		openCount[root] = (openCount[root] or 1) - 1

		if openCount[root] <= 0 then
			drop(root)
		end
	end

	--[[
		@param root Instance
		Listens for folders and models added under the root or removed from it.
	]]
	local function listen(root: Instance)
		listeners[root] = {
			root.DescendantAdded:Connect(function(instance)
				if shown(instance) then
					mark(instance)
				end
			end),
			root.DescendantRemoving:Connect(function(instance)
				if not shown(instance) then
					return
				end

				-- with deferred signals the Parent is already nil, so rescan the node it was listed under
				local parentNode = listedIn[instance]

				if parentNode then
					listedIn[instance] = nil
					enqueue(parentNode)
				else
					mark(instance)
				end

				if nodes[instance] then
					nodes[instance] = nil
					owner[instance] = nil
					close(instance, root)
				end
			end),
		}
	end

	return {
		Roots = roots,
		Expanded = expanded,
		Version = version,
		Get = function(instance)
			return nodes[instance]
		end,
		Expand = function(instance)
			local node = nodes[instance]
			local root = owner[instance]

			if destroyed or not node or not root or expanded[instance] then
				return
			end

			expanded[instance] = true
			openCount[root] = (openCount[root] or 0) + 1

			if not listeners[root] then
				listen(root)
			end

			if node.Children == nil then
				enqueue(node)
			end

			changed = true
			bump()
		end,
		Collapse = function(instance)
			local root = owner[instance]

			if destroyed or not root then
				return
			end

			close(instance, root)
			changed = true
			bump()
		end,
		Invalidate = function(instance)
			if not destroyed then
				mark(instance)
			end
		end,
		Destroy = function()
			destroyed = true

			for root in listeners do
				for _, connection in listeners[root] do
					connection:Disconnect()
				end
			end

			table.clear(listeners)
			table.clear(nodes)
			table.clear(owner)
			table.clear(listedIn)
			table.clear(queue)
			table.clear(queued)
		end,
	}
end

return PlaceTree
