local EnemySpawn = {}

-- Pobieramy definicje pokoi, aby sprawdzać ich rozmiar (small/medium/large)
local roomTypes = require("maps.roomTypes")

local TILE_SIZE = 64
local CHUNK_SIZE = 64

-- Funkcja do spawnowania wrogów wewnątrz pokoi
function EnemySpawn.spawnInRooms(enemies, EnemyDefinitions, dungeon, cx, cy)
    -- Domyślnie chunk 0,0 jeśli nie podano
    cx = cx or 0
    cy = cy or 0

    -- Lista zwykłych wrogów (miniony)
    local minionTypes = {
        EnemyDefinitions.SLIME_ID,
        EnemyDefinitions.RED_SLIME_ID,
        EnemyDefinitions.BLUE_SLIME_ID,
        EnemyDefinitions.GREEN_SLIME_ID,
    }
    
    -- Iterujemy przez wszystkie wygenerowane pokoje
    for _, room in ipairs(dungeon.roomsArray) do
        
        -- Pokój startowy
        if room.type ~= "startRoom" then
            
            local spawnCount = 5
            local size = "medium" -- domyślny rozmiar

            -- 1. SPRAWDZANIE ROZMIARU POKOJU
            if roomTypes[room.type] and roomTypes[room.type].size then
                size = roomTypes[room.type].size
            else
                -- Fallback: obliczanie z powierzchni (w kafelkach)
                local area = (room.width / TILE_SIZE) * (room.height / TILE_SIZE)
                if area < 50 then size = "small"
                elseif area > 150 then size = "large"
                else size = "medium" end
            end

            -- 2. LOGIKA ILE I JAKICH WROGÓW
            if size == "small" then
                spawnCount = love.math.random(1, 3)

            elseif size == "medium" then
                spawnCount = love.math.random(4, 6)

            elseif size == "large" then
                -- === TU JEST BOSS ===
                -- W dużym pokoju ZAWSZE respi się 1 Boss
                local bx, by = EnemySpawn.getRandomPosInRoom(room, cx, cy)
                enemies:spawnEnemy(EnemyDefinitions.BOSS_SLIME_ID, bx, by, nil, nil)

                -- Oraz dużo minionów dookoła
                spawnCount = love.math.random(8, 12)
            end

            -- 3. SPAWNOWANIE MINIONÓW (Zwykłe moby)
            for i = 1, spawnCount do
                local randomSlimeID = minionTypes[love.math.random(#minionTypes)]
                
                -- Oblicz losową pozycję w pokoju
                local wx, wy = EnemySpawn.getRandomPosInRoom(room, cx, cy)
                
                enemies:spawnEnemy(randomSlimeID, wx, wy, nil, nil)
            end
        end
    end
end

-- Funkcja pomocnicza: Zwraca losowe X, Y (piksele) wewnątrz podanego pokoju
function EnemySpawn.getRandomPosInRoom(room, cx, cy)
    local padding = 2 -- Margines 2 kratek od ściany, żeby boss nie utknął
    
    -- Konwersja z pikseli na kafelki lokalne w chunku (bo room.x jest w kafelkach w Twoim kodzie Leaf)
    -- UWAGA: W Twoim generatorze room.x jest w kaflach (1-64), więc używamy tego bezpośrednio.
    
    local minTx = room.x + padding
    local maxTx = room.x + room.width - 1 - padding

    local minTy = room.y + padding
    local maxTy = room.y + room.height - 1 - padding

    -- Zabezpieczenie, gdyby pokój był za mały na padding
    if minTx > maxTx then minTx = room.x; maxTx = room.x + room.width - 1 end
    if minTy > maxTy then minTy = room.y; maxTy = room.y + room.height - 1 end

    local tx = love.math.random(minTx, maxTx)
    local ty = love.math.random(minTy, maxTy)

    -- Konwersja na światowe piksele
    -- (Chunk Offset + Tile Offset) * Rozmiar Kafelka
    local worldX = (cx * CHUNK_SIZE + tx - 1) * TILE_SIZE + (TILE_SIZE / 2)
    local worldY = (cy * CHUNK_SIZE + ty - 1) * TILE_SIZE + (TILE_SIZE / 2)

    return worldX, worldY
end

return EnemySpawn