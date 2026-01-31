local roomTypes = require("maps.roomTypes")

local dungeon = {}
local stuffToDraw = {}

local serpent = require("libraries/serpent")
local structures = require("maps.structures") 

local physicsWorld = nil 

dungeon.colliders = {} 
dungeon.chunks = {} 
dungeon.objectLayers = {} 
dungeon.structuresOnMap = {}
dungeon.roomsArray = {}

-- Zmienna przechowująca nazwę obecnego świata
local currentWorldName = "default_world"

local CHUNK_SIZE = 64
local TILE_SIZE  = 64
-- ZMIANA: Zwiększamy szerokość do 5 (320px), żeby było bardzo szeroko
local CORRIDOR_WIDTH = 3 
local CHUNK_SEED = os.time()

local WALL  = 0
local FLOOR = 384

local startRoom = false

-- === ŁADOWANIE TEKSTUR ===
local imgZiemia = nil
if love.filesystem.getInfo("sprites/ziemia.png") then
    imgZiemia = love.graphics.newImage("sprites/ziemia.png")
end

-- DODANO: Ładowanie tekstury kamienia dla ścian
local imgKamien = nil
if love.filesystem.getInfo("sprites/kamien.png") then
    imgKamien = love.graphics.newImage("sprites/kamien.png")
end

-- === ZARZĄDZANIE ŚWIATEM ===

function dungeon.setWorldName(name)
    if name and name ~= "" then
        currentWorldName = name
    else
        currentWorldName = "default_world"
    end
    
    if physicsWorld then
        for cx, chunkY in pairs(dungeon.colliders) do
            for cy, wallsList in pairs(chunkY) do
                for _, wall in ipairs(wallsList) do
                    if wall.collider and not wall.collider:isDestroyed() then
                        wall.collider:destroy()
                    end
                end
            end
        end
    end

    dungeon.chunks = {}
    dungeon.colliders = {}
    dungeon.objectLayers = {}
    dungeon.structuresOnMap = {}
    dungeon.roomsArray = {} 
    startRoom = false 
    
    CHUNK_SEED = os.time() + #currentWorldName 
    
    print("Dungeon: Świat ustawiony na: " .. currentWorldName .. " - Pamięć wyczyszczona.")
end

function dungeon.setPhysicsWorld(world)
    physicsWorld = world
end

function dungeon.getAllWalls()
    local allWalls = {}
    for cx, chunkY in pairs(dungeon.colliders) do
        for cy, wallsList in pairs(chunkY) do
            for _, wall in ipairs(wallsList) do
                table.insert(allWalls, wall) 
            end
        end
    end
    return allWalls
end

function dungeon.loadChunkPhysics(cx, cy)
    if not physicsWorld then return {} end 

    dungeon.getChunk(cx, cy) 
    
    dungeon.colliders[cx] = dungeon.colliders[cx] or {}
    if dungeon.colliders[cx][cy] then return dungeon.colliders[cx][cy] end

    local wallsData = dungeon.getChunkObjects(cx, cy)
    local chunkWalls = {}

    for _, obj in ipairs(wallsData) do
        local wall = {
            x = obj.x, y = obj.y,
            w = obj.width, h = obj.height,
            collider = physicsWorld:newRectangleCollider(obj.x, obj.y, obj.width, obj.height)
        }
        wall.collider:setType("static")
        wall.collider:setCollisionClass("Wall")
        table.insert(chunkWalls, wall)
    end
    
    dungeon.colliders[cx][cy] = chunkWalls
    return chunkWalls
end

function dungeon.update(playerX, playerY) 
    local tx = math.floor(playerX / TILE_SIZE)
    local ty = math.floor(playerY / TILE_SIZE)
    local cx = math.floor(tx / CHUNK_SIZE)
    local cy = math.floor(ty / CHUNK_SIZE)

    dungeon.getChunk(cx, cy) 
    dungeon.loadChunkPhysics(cx, cy) 
end

-- === LOGIKA GENERATORA BSP ===

Leaf = {}
Leaf.__index = Leaf

function Leaf:new(x, y, w, h, depth)
    local l = setmetatable({}, Leaf)
    l.x, l.y, l.width, l.height = x, y, w, h
    l.leftChild, l.rightChild = nil, nil
    l.room = nil
    l.depth = (depth or 0) + 1
    return l
end

function Leaf:split(minSize)
    if self.leftChild or self.rightChild then return false end

    local splitH = math.random(0,1) == 1
    if self.width > self.height then splitH = false end
    if self.height > self.width then splitH = true end

    local max = splitH and (self.height - minSize) or (self.width - minSize)
    if max <= minSize or self.depth > 5 then
        self:createRoom()
        return false
    end

    local split = math.random(minSize, max)
    if splitH then
        self.leftChild  = Leaf:new(self.x, self.y, self.width, split, self.depth)
        self.rightChild = Leaf:new(self.x, self.y + split, self.width, self.height - split, self.depth)
    else
        self.leftChild  = Leaf:new(self.x, self.y, split, self.height, self.depth)
        self.rightChild = Leaf:new(self.x + split, self.y, self.width - split, self.height, self.depth)
    end
    return true
end

function Leaf:createRoom(roomTypeName)
    if self.room then return end
    if self.leftChild or self.rightChild then
        if self.leftChild then self.leftChild:createRoom() end
        if self.rightChild then self.rightChild:createRoom() end
        return
    end

    if not roomTypeName then
        if startRoom then
            local roomRoulette = {}
            for name, roomObject in pairs(roomTypes) do
                local tickets = math.max(1, roomObject.rouletteTickets or 1)
                for i = 1, tickets do table.insert(roomRoulette, name) end
            end
            roomTypeName = roomRoulette[math.random(#roomRoulette)]
        else
            roomTypeName = "startRoom"
            startRoom = true
        end
    end

    local roomType = roomTypes[roomTypeName]
    local minDimension = 6
    local rw = math.max(minDimension, self.width * 0.7)
    local rh = math.max(minDimension, self.height * 0.7)
    local rx = math.random(self.x + 1, self.x + self.width - rw - 1)
    local ry = math.random(self.y + 1, self.y + self.height - rh - 1)

    self.room = {
        type = roomTypeName,
        x = rx, y = ry, width = rw, height = rh,
        structures = roomType.structures
    }
    table.insert(dungeon.roomsArray, self.room)
end

function Leaf:getRooms()
    local r = {}
    if self.room then table.insert(r, self.room) end
    if self.leftChild then for _,v in ipairs(self.leftChild:getRooms()) do table.insert(r,v) end end
    if self.rightChild then for _,v in ipairs(self.rightChild:getRooms()) do table.insert(r,v) end end
    return r
end

local function setSeed(cx, cy)
    local seed = CHUNK_SEED + cx * 912931 + cy * 192837
    math.randomseed(seed)
end

-- === KORYTARZE ===
local function createCorridor(map, w, roomA, roomB)
    local x1 = math.floor(roomA.x + roomA.width / 2)
    local y1 = math.floor(roomA.y + roomA.height / 2)
    local x2 = math.floor(roomB.x + roomB.width / 2)
    local y2 = math.floor(roomB.y + roomB.height / 2)

    -- Funkcja ryjąca korytarz o szerokości CORRIDOR_WIDTH (teraz 5)
    local function carve(tx, ty)
        local offset = math.floor(CORRIDOR_WIDTH / 2) -- offset będzie wynosił 2
        for dx = -offset, offset do -- pętla od -2 do 2 (czyli 5 kratek)
            for dy = -offset, offset do
                local nx, ny = tx + dx, ty + dy
                if nx >= 1 and nx <= w and ny >= 1 and ny <= w then
                    map[(ny - 1) * w + nx] = FLOOR
                end
            end
        end
    end

    if math.random(0, 1) == 0 then
        for x = math.min(x1, x2), math.max(x1, x2) do carve(x, y1) end
        for y = math.min(y1, y2), math.max(y1, y2) do carve(x2, y) end
    else
        for y = math.min(y1, y2), math.max(y1, y2) do carve(x1, y) end
        for x = math.min(x1, x2), math.max(x1, x2) do carve(x, y2) end
    end
end

-- === OBSŁUGA STRUKTUR I ŚCIAN ===

local function generateWallsObjects(map, w, h, cx, cy)
    local walls = {}
    local visited = {}
    for y = 1, h do
        for x = 1, w do
            local index = (y - 1) * w + x
            if map[index] == WALL and not visited[index] then
                local endX = x
                while endX < w and map[(y - 1) * w + (endX + 1)] == WALL and not visited[(y - 1) * w + (endX + 1)] do
                    endX = endX + 1
                end
                local rectW = endX - x + 1
                local rectH = 1
                local endY = y
                while endY < h do
                    local canExtend = true
                    for checkX = x, endX do
                        if map[endY * w + checkX] ~= WALL or visited[endY * w + checkX] then canExtend = false; break end
                    end
                    if canExtend then endY, rectH = endY + 1, rectH + 1 else break end
                end
                for markY = y, endY do for markX = x, endX do visited[(markY - 1) * w + markX] = true end end
                table.insert(walls, {
                    x = (cx * w + x - 1) * TILE_SIZE, y = (cy * h + y - 1) * TILE_SIZE,
                    width = rectW * TILE_SIZE, height = rectH * TILE_SIZE
                })
            end
        end
    end
    return { objects = walls }
end

local function placeStructures(rooms, cx, cy)
    local placed = {}
    for _, room in ipairs(rooms) do
        local roomObject = roomTypes[room.type]
        if roomObject and roomObject.structures then
            for _, structure in ipairs(roomObject.structures) do
                local rx = (cx * CHUNK_SIZE + room.x + math.random(0, room.width - 1)) * TILE_SIZE
                local ry = (cy * CHUNK_SIZE + room.y + math.random(0, room.height - 1)) * TILE_SIZE
                local data = structures[structure.name]
                if data then
                    table.insert(placed, { name = structure.name, data = data, x = rx, y = ry })
                end
            end
        end
    end
    return placed
end

-- === GŁÓWNA LOGIKA CHUNKÓW ===

function dungeon.generateChunk(cx, cy)
    setSeed(cx, cy)
    local w, h = CHUNK_SIZE, CHUNK_SIZE
    local map = {}
    for i=1,w*h do map[i] = WALL end

    local root = Leaf:new(1,1,w,h)
    local leaves = {root}
    local split = true
    while split do
        split = false
        for i=#leaves,1,-1 do
            if leaves[i]:split(6) then
                table.insert(leaves, leaves[i].leftChild); table.insert(leaves, leaves[i].rightChild)
                table.remove(leaves, i); split = true
            end
        end
    end

    root:createRoom()
    local rooms = root:getRooms()
    for _,room in ipairs(rooms) do
        for y=room.y, room.y + room.height - 1 do
            for x=room.x, room.x + room.width - 1 do map[(y-1)*w + x] = FLOOR end
        end
    end
    
    -- Korytarze generujemy PRZED ścianami
    for i = 2, #rooms do createCorridor(map, CHUNK_SIZE, rooms[i-1], rooms[i]) end

    local structs = placeStructures(rooms, cx, cy)
    local wallsLayer = generateWallsObjects(map, w, h, cx, cy)

    return map, wallsLayer, structs
end

local currentlyGenerating = {}

function dungeon.getChunk(cx, cy)
    dungeon.chunks[cx] = dungeon.chunks[cx] or {}
    dungeon.objectLayers[cx] = dungeon.objectLayers[cx] or {}
    dungeon.structuresOnMap[cx] = dungeon.structuresOnMap[cx] or {}

    if dungeon.chunks[cx][cy] then return dungeon.chunks[cx][cy] end

    currentlyGenerating[cx] = currentlyGenerating[cx] or {}
    if currentlyGenerating[cx][cy] then
        local tempMap = {}; for i = 1, CHUNK_SIZE*CHUNK_SIZE do tempMap[i] = WALL end
        return tempMap
    end

    currentlyGenerating[cx][cy] = true
    local worldDir = "worlds/" .. currentWorldName
    local chunksDir = worldDir .. "/chunks"
    if not love.filesystem.getInfo(chunksDir) then love.filesystem.createDirectory(chunksDir) end
    
    local file = chunksDir .. "/" .. cx .. "_" .. cy .. ".lua"
    
    if love.filesystem.getInfo(file) then
        local chunkLoader = love.filesystem.load(file)
        if chunkLoader then
            local success, data = pcall(chunkLoader)
            if success and data and data.map and data.walls then
                dungeon.chunks[cx][cy] = data.map
                dungeon.objectLayers[cx][cy] = data.walls
                dungeon.structuresOnMap[cx][cy] = data.structs or {} 
                currentlyGenerating[cx][cy] = nil
                return data.map
            end
        end
    end

    local map, wallsLayer, structs = dungeon.generateChunk(cx, cy)
    dungeon.chunks[cx][cy] = map
    dungeon.objectLayers[cx][cy] = wallsLayer
    dungeon.structuresOnMap[cx][cy] = structs

    love.filesystem.write(file, serpent.dump({ map = map, walls = wallsLayer, structs = structs }))

    currentlyGenerating[cx][cy] = nil
    return map
end

function dungeon.getTile(wx, wy)
    local tx = math.floor(wx / TILE_SIZE)
    local ty = math.floor(wy / TILE_SIZE)
    local cx = math.floor(tx / CHUNK_SIZE)
    local cy = math.floor(ty / CHUNK_SIZE)
    local lx, ly = tx % CHUNK_SIZE + 1, ty % CHUNK_SIZE + 1
    local chunk = dungeon.getChunk(cx, cy)
    return chunk[(ly - 1) * CHUNK_SIZE + lx]
end

function dungeon.getChunkObjects(cx, cy)
    dungeon.getChunk(cx, cy)
    return (dungeon.objectLayers[cx] and dungeon.objectLayers[cx][cy]) and dungeon.objectLayers[cx][cy].objects or {}
end

-- === FUNKCJA RYSOWANIA (KOLORY) ===
function dungeon.draw(drawTile, playerX, playerY)
    local tx = math.floor(playerX / TILE_SIZE); local ty = math.floor(playerY / TILE_SIZE)
    local cx = math.floor(tx / CHUNK_SIZE); local cy = math.floor(ty / CHUNK_SIZE)

    local chunk = dungeon.getChunk(cx, cy)
    for y = 1, CHUNK_SIZE do
        for x = 1, CHUNK_SIZE do
            local tile = chunk[(y-1)*CHUNK_SIZE + x]
            local posX = (cx * CHUNK_SIZE + x - 1) * TILE_SIZE
            local posY = (cy * CHUNK_SIZE + y - 1) * TILE_SIZE

            if tile == FLOOR then
                if imgZiemia then
                    local noise = (math.sin(posX * 12.9898 + posY * 78.233) * 43758.5453) % 1
                    
                    
                    local r = 0.5 + (0.9 - 0.5) * noise
                    local g = 0.6 + (0.7 - 0.6) * noise
                    local b = 1.0 + (0.5 - 1.0) * noise

                    love.graphics.setColor(r, g, b, 1.0)
                    love.graphics.draw(imgZiemia, posX, posY)
                    love.graphics.setColor(1.0, 1.0, 1.0, 1.0) 
                else
                    drawTile(tile, posX, posY)
                end
            else
                -- Obsługa renderowania ścian kamieniem
                if imgKamien then
                    
                    local noise = (math.sin(posX * 5.9898 + posY * 98.233) * 56758.5453) % 1
                    
                    local r, g, b
                    
                    -- Warianty szare i zimne
                        if noise < 0.25 then
                            -- Wariant 1:
                            r, g, b = 0.35, 0.36, 0.42 
                        elseif noise < 0.50 then
                            -- Wariant 2:
                            r, g, b = 0.42, 0.43, 0.48 
                        elseif noise < 0.75 then
                            -- Wariant 3:
                            r, g, b = 0.30, 0.31, 0.38 
                        else
                            -- Wariant 4:
                            r, g, b = 0.48, 0.49, 0.55 
                        end
                    love.graphics.setColor(r, g, b, 1.0)
                    love.graphics.draw(imgKamien, posX, posY)
                    love.graphics.setColor(1.0, 1.0, 1.0, 1.0)
                else
                    -- Jeśli nie ma tekstury kamienia, rysujemy standardowo
                    drawTile(tile, posX, posY)
                end
            end
        end
    end

    if dungeon.structuresOnMap[cx] and dungeon.structuresOnMap[cx][cy] then
        for _, s in ipairs(dungeon.structuresOnMap[cx][cy]) do
            if s.data and s.data.image then
                if not s.imageCached then s.imageCached = love.graphics.newImage(s.data.image) end
                local img = s.imageCached
                local sx = (s.data.intendedScale and s.data.intendedScale.x) or 1
                local sy = (s.data.intendedScale and s.data.intendedScale.y) or 1
                love.graphics.draw(img, s.x, s.y, 0, sx, sy, img:getWidth() / 2, img:getHeight())
            end
        end
    end
end

function dungeon.getSpawnPoint()
    dungeon.getChunk(0, 0)
    if #dungeon.roomsArray > 0 then
        local r = dungeon.roomsArray[1]
        return (r.x + r.width / 2) * TILE_SIZE, (r.y + r.height / 2) * TILE_SIZE
    end
    return 300, 300
end

return dungeon