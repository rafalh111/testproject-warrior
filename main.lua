-- biblioteki
local wf = require "libraries/windfield"
local camera = require "libraries/camera"
local anim8 = require "libraries/anim8"
local sti = require "libraries/sti"

-- Wstępne ładowanie kontrolek
local controls = require("controls")

-- Obiekt stanu gry
local Game = {}
Game.controls = controls 

-- Globalne zmienne gry
world = nil
cam = nil

-- Globalne shimy dla MapKey/GetBoundKey
function MapKey(key) 
    if Game.controls and Game.controls.MapKey then
        return Game.controls.MapKey(key) 
    end
    return key
end
function GetBoundKey(actionName) 
    if Game.controls and Game.controls.GetBoundKey then
        return Game.controls.GetBoundKey(actionName) 
    end
    return actionName
end
_G.MapKey = MapKey
_G.GetBoundKey = GetBoundKey


-- ŁADOWANIE MODUŁÓW GRY
local utf8 = require("utf8")
local arcade = require("minigry.arcade")
local snake = require("minigry.snake")
local dungeon = require("maps.dungeon")

bullets = require("combat.bullets")     _G.bullets = bullets
enemies = require("combat.enemieslogic")    _G.enemies = enemies

local EnemyDefinitions = require("combat.enemieslist")
local yetAnotherEnemies = require("combat.slimerenderer")

player = require("playerstuff.player") _G.player = player
local leveling = require("playerstuff.leveling")
local EnemySpawn = require("combat.enemyspawn")
local debugMenu = require("debugmenu")
local mapItems = require("maps.mapitems")
local quickslots = require("playerstuff.quickslots")

inventory = require("playerstuff.inventory") _G.inventory = inventory
local itemsData = require("playerstuff.items")
local minimap = require("maps.minimap")
local bars = require("playerstuff.bars")
local pickup = require("playerstuff.pickupitemy")
local menu = require("menu")


_G.scale = 1.0 


function love.load()
    -- Inicjalizacja obiektu gry

    _G.Game = Game
    Game.map = { layers = {}, width = 512, height = 512, tilewidth = 64, tileheight = 64 }
    
    world = wf.newWorld(0, 0) 
    _G.world = world
    Game.world = world
    
    cam = camera() 
    _G.cam = cam
    Game.cam = cam
    
    love.graphics.setDefaultFilter("nearest", "nearest")

    -- === SEKCJA AUDIO ===
    
    Game.music = {}
    
    if love.filesystem.getInfo("audio/menu.mp3") then
        Game.music.menu = love.audio.newSource("audio/menu.mp3", "stream")
        Game.music.menu:setLooping(true)
    end
    
    if love.filesystem.getInfo("audio/game.mp3") then
        Game.music.playing = love.audio.newSource("audio/game.mp3", "stream")
        Game.music.playing:setLooping(true)
    end

    -- === SEKCJA DIAGNOSTYCZNA CZCIONEK ===
    Game.fonts = {}
    local defaultFontSize = 18
    Game.fonts.default = love.graphics.newFont(defaultFontSize)
    love.graphics.setFont(Game.fonts.default)

    print("MAIN.LUA LOAD (DIAG): Ustawiono domyślną czcionkę o rozmiarze " .. tostring(defaultFontSize))
    -- Wstępnie ustawiamy skalę globalną 
    local w, h = love.graphics.getWidth(), love.graphics.getHeight()
    _G.scale = w / 1920 
    print("MAIN.LUA LOAD (DIAG): Global Scale (_G.scale) = " .. tostring(_G.scale))
    -- ======================================


    dungeon.setPhysicsWorld(world)

    world:addCollisionClass('Player')
    world:addCollisionClass('Enemy')
    world:addCollisionClass('Bullet')
    world:addCollisionClass('Wall')

    -- Przypisanie do obiektu Game
    Game.bullets = bullets
    Game.enemies = enemies
    Game.player = player
    Game.inventory = inventory
    Game.itemsData = itemsData
    Game.menu = menu
    Game.leveling = leveling
    Game.quickslots = quickslots
    Game.arcade = arcade
    Game.snake = snake
    Game.minimap = minimap
    Game.bars = bars
    Game.pickup = pickup
    Game.dungeon = dungeon

    -- Inicjalizacje modułów
    bullets:init(world, enemies, player)
    bullets:load()
    enemies:init(world)

    
    menu:init(Game) -- Przekazujemy Game do init menu
    Game.state = "menu"
    Game.debugMode = false
    
    controls.init(menu)

    -- ZMIANA A: Wymuszamy odświeżenie pozycji HUD po załadowaniu
    if Game.bars and Game.bars.recalculatePosition then
        Game.bars:recalculatePosition()
        print("MAIN.LUA LOAD (DIAG): Wymuszenie bars:recalculatePosition.")
    end
    
    -- POPRAWKA MINIMAPY: Ustawienie mobilnej skali, a następnie przeliczenie pozycji
    if type(Game.minimap) == 'table' and Game.minimap.setMobileScale and Game.minimap.recalculatePosition then
        Game.minimap:setMobileScale() -- Ustawienie mniejszej skali, jeśli jest mobilny
        Game.minimap:recalculatePosition(Game.map)
        print("MAIN.LUA LOAD (DIAG): Wymuszenie minimap:recalculatePosition po ustawieniu skali.")
    end
    
    -- Inventory
    inventory:init()
    itemsData:loadImages()
    inventory.items = {}

    local startingItems = { "BUZZGAREN", "StaminaRing", "helmet", "chestplate", "pants", "boots", "Shotgun", "AssaultRifle" }
    for i, itemName in ipairs(startingItems) do
        local item = { itemType = itemName, data = itemsData[itemName], equipped = false, amount = 1 }
        inventory.items[i] = item
        
        if itemName == "Shotgun" then
            inventory:equipItem(item)
        end
    end

    -- Quickslots
    quickslots:setDependencies(inventory)
    quickslots:init()

    mapItems.init(Game.map, inventory, itemsData)
    leveling:init(player)

    -- Player Setup
    player:load(world, anim8)
    
    -- Ustawiamy domyślny nick, dopóki gracz go nie ustawi w menu
    if not Game.player.name then
        Game.player.name = "NO NAME" 
    end


    -- Ustawianie ścian dla pocisków (Generowanie mapy)
    dungeon.getChunk(0, 0)
    walls = dungeon.getAllWalls()
    bullets:setWalls(walls)

    -- === TUTAJ DODAJEMY SPAWNOWANIE WROGÓW ===
    -- Musi być PO dungeon.getChunk(0,0), bo dopiero wtedy istnieją pokoje
    EnemySpawn.spawnInRooms(enemies, EnemyDefinitions, dungeon, 0, 0)
    -- =========================================

    print("Game loaded with state:", Game.state)

    if player and player.collider and player.collider.setPosition then
        player.collider:setPosition(32 * 64 / 2, 32 * 64 / 2)
    end
end

function drawTile(tile, x, y)
    if tile == 0 then
        love.graphics.setColor(0.1, 0.1, 0.1)
        love.graphics.rectangle("fill", x, y, 64, 64)
    elseif tile == 384 then
        love.graphics.setColor(0.6, 0.6, 0.6)
        love.graphics.rectangle("fill", x, y, 64, 64)
    end
    love.graphics.setColor(1,1,1)
end

-- === DODANA FUNKCJA OBSŁUGI ZMIANY ROZMIARU OKNA ===
function love.resize(w, h)
    -- AKTUALIZACJA GLOBALNEJ SKALI
    _G.scale = w / 1920 
    print("MAIN.LUA RESIZE (DIAG): Odświeżono globalną skalę: " .. tostring(_G.scale))
    
    -- Aktualizacja pozycji inwentarza przy zmianie rozmiaru okna
    if Game and Game.inventory and Game.inventory.recalculatePosition then
        Game.inventory:recalculatePosition()
        print("MAIN.LUA RESIZE (DIAG): Wymuszenie inventory:recalculatePosition.")
    end
    
    -- Aktualizujemy przyciski kontrolera przy zmianie rozmiaru okna
    if Game.controls and Game.controls.refreshControls then
        Game.controls:refreshControls()
    end
    
    -- ZMIANA B: ODŚWIEŻENIE ELEMENTÓW HUD
    if Game.bars and Game.bars.recalculatePosition then
        Game.bars:recalculatePosition()
    end
    
    -- ZMIANA C: ODŚWIEŻENIE MINIMAPY Z NOWĄ SKALĄ/WYMIAREM
    if type(Game.minimap) == 'table' and Game.minimap.setMobileScale and Game.minimap.recalculatePosition then
        Game.minimap:setMobileScale() -- Ustawienie mniejszej skali
        Game.minimap:recalculatePosition(Game.map) 
    end
end

-- === LOGIKA PRZEŁĄCZANIA MUZYKI ===
local function updateMusic()
    local isMenuState = (Game.state == "menu" or Game.state == "nick_input" or 
                         Game.state == "world_input" or Game.state == "load_world" or 
                         Game.state == "options")

    if isMenuState then
        if Game.music.playing then Game.music.playing:stop() end
        if Game.music.menu and not Game.music.menu:isPlaying() then
            Game.music.menu:play()
        end
    elseif Game.state == "playing" then
        if Game.music.menu then Game.music.menu:stop() end
        if Game.music.playing and not Game.music.playing:isPlaying() then
            Game.music.playing:play()
        end
    else
        -- Opcjonalnie zatrzymaj wszystko w innych stanach (np. snake)
        if Game.music.menu then Game.music.menu:stop() end
        if Game.music.playing then Game.music.playing:stop() end
    end
end


function love.update(dt)
    -- Aktualizacja muzyki niezależnie od blokady update'u gry
    updateMusic()

    
    -- Blokujemy update gry dla WSZYSTKICH stanów menu
    if Game.state == "menu" or 
       Game.state == "nick_input" or 
       Game.state == "world_input" or 
       Game.state == "load_world" or 
       Game.state == "options" then 
        return 
    end

    if Game.state == "playing" then
        world:update(dt)

        if not Game.inventory.isOpen then
            Game.player:update(dt)
            Game.arcade:update(dt, Game.player)
        else
            Game.player.collider:setLinearVelocity(0, 0)
        end

        cam:lookAt(Game.player.x, Game.player.y)

        local w, h = love.graphics.getWidth(), love.graphics.getHeight()
        local mapW, mapH = Game.map.width * Game.map.tilewidth, Game.map.height * Game.map.tileheight
        if cam.x < w / 2 then cam.x = w / 2 end
        if cam.y < h / 2 then cam.y = h / 2 end
        if cam.x > (mapW - w / 2) then cam.x = (mapW - w / 2) end
        if cam.y > (mapH - h / 2) then cam.y = (mapH - h / 2) end

        Game.pickup.update(Game.player, Game.inventory, Game.inventory.itemsOnMap, Game.itemsData)
    elseif Game.state == "snake" then
        Game.snake:update(dt)
    end

    bullets:update(dt)
    enemies:update(dt)

    dungeon.update(Game.player.x, Game.player.y)
    bullets:setWalls(dungeon.getAllWalls())
end

function love.draw()
    
    -- Rysuje menu dla WSZYSTKICH stanów menu
    if Game.state == "menu" or 
       Game.state == "nick_input" or 
       Game.state == "world_input" or 
       Game.state == "load_world" or 
       Game.state == "options" then
        
        Game.menu.draw(Game) 
        return
    end

    if Game.state == "playing" then
        cam:attach()
            dungeon.draw(drawTile, Game.player.x, Game.player.y)

            Game.arcade:draw(Game.debugMode)
            
            mapItems.draw(Game.inventory)
            
            Game.player:draw()
            bullets:draw()
            enemies:draw()
        cam:detach()

        Game.minimap.draw(Game.map, Game.player)
        Game.bars:draw(Game.player)
        Game.leveling:draw()

        Game.quickslots:draw()

        if Game.inventory.isOpen then
            love.graphics.setColor(0, 0, 0, 0.5)
            love.graphics.rectangle("fill", 0, 0, love.graphics.getWidth(), love.graphics.getHeight())
            love.graphics.setColor(1, 1, 1)
        end

        Game.inventory:draw()
        
        -- === RYSOWANIE PRZYCISKÓW HUD (OPCJE/EKWIPUNEK) ORAZ MOBILNYCH ===
        -- Używamy głównego kontrolera do rysowania wszystkich elementów HUD
        if Game.controls and Game.controls.draw then
            Game.controls.draw(Game)
        end
        ---------------------------------------------------------------------

    elseif Game.state == "snake" then
        Game.snake:draw()
    end

    if Game.debugMode then
        debugMenu.draw(Game.player, cam, world, dungeon, Game.inventory, Game.arcade, Game.enemies)
    end
end

-- PRZEKIEROWANIA WEJŚCIA DLA KONTROLEK

function love.textinput(t)
    controls.textinput(t, Game)
end

function love.keypressed(key)
    controls.keypressed(key, Game)
end

function love.mousepressed(x, y, button)
    controls.mousepressed(x, y, button, Game)
end

function love.mousereleased(x, y, button)
    controls.mousereleased(x, y, button, Game)
end

function love.wheelmoved(x, y)
    controls.wheelmoved(x, y, Game)
end


-- LOGIKA MOUSEMOVED

function love.mousemoved(x, y, dx, dy, istouch)
    -- 1. Obsługa ruchu kamery (z controls.lua)
    controls.mousemoved(x, y, dx, dy)
    
    -- 2. Obsługa ruchu w inwentarzu (dla drag & drop/podświetleń)
    if _G.inventory and _G.inventory.mousemoved then
        _G.inventory:mousemoved(x, y, dx, dy, istouch)
    end
end


-- ANDROID / IOS TOUCH INPUT HANDLING

function love.touchpressed(id, x, y, pressure)
    controls.touchpressed(id, x, y, pressure, Game)
end

function love.touchmoved(id, x, y, dx, dy, pressure)
    controls.touchmoved(id, x, y, dx, dy, pressure, Game)
end

function love.touchreleased(id, x, y, pressure)
    controls.touchreleased(id, x, y, pressure, Game)
end