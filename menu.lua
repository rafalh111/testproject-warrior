local utf8 = require("utf8")
local menu = {}

-- CZCIONKI (OK)
local largeFont = love.graphics.newFont(24) 
local smallFont = love.graphics.newFont(12) 
local inputFont = love.graphics.newFont(20) 

-- STAN MENU (OK)
menu.buttons = {}
menu.selectedButton = 1

-- Flagi do imienia
menu.gameStarted = false 
menu.playerNameInput = ""
local PLAYER_NAME_MAX_LENGTH = 16

-- ZMIENNE: Obsługa nazwy świata i listy światów
menu.worldNameInput = ""
local WORLD_NAME_MAX_LENGTH = 20
menu.worldList = {} -- Lista folderów znalezionych w AppData
menu.selectedWorldIndex = 1 -- Który świat jest zaznaczony na liście
menu.worldListScroll = 0 -- Do przewijania listy (opcjonalnie)

-- Panel ustawień (Zostawiamy tylko stałe rozmiary)
menu.settingsOpen = false
menu.volume = 1 
menu.fpsLimit = 60 
-- Zmienione na lokalne stałe, aby użyć ich do centrowania:
local SETTINGS_WIDTH = 400
local SETTINGS_HEIGHT = 300

-- ZMIENNE do obsługi kliknięcia/dotyku mobilnego (cooldown)
menu.isMouseDown = false
menu.lastPressTime = 0
local PRESS_THRESHOLD = 0.3 

-- (Reszta ustawień, keyBindings itp., bez zmian)
menu.keyBindings = {
    Up = "w", Left = "a", Down = "s", Right = "d",
    Inventory = "e", Sprint = "lshift", Jump = "space", Reload = "r",
}
menu.keySettingOpen = false
menu.editingKey = nil 
menu.settingsSelected = 1 
menu.settingsMax = 3
menu.keyBindingsSelected = 1
local keyNamesSorted = {} 

local function GetSortedKeyNames()
    return {
        "Up", "Left", "Down", "Right", "Inventory", 
        "Sprint", "Jump", "Reload",
    }
end

-- NOWA FUNKCJA: Pobiera listę światów z folderu "worlds"
function menu:refreshWorldList()
    menu.worldList = {}
    local worldsDir = "worlds"
    
    -- Upewnij się, że katalog istnieje
    if not love.filesystem.getInfo(worldsDir) then
        love.filesystem.createDirectory(worldsDir)
    end
    
    local items = love.filesystem.getDirectoryItems(worldsDir)
    for _, item in ipairs(items) do
        local info = love.filesystem.getInfo(worldsDir .. "/" .. item)
        if info and info.type == "directory" then
            table.insert(menu.worldList, item)
        end
    end
    menu.selectedWorldIndex = 1
end

-- AKTUALIZACJA LISTY PRZYCISKÓW (New Game / Load World)
function menu:updateButtons(Game)
    menu.buttons = {}
    
    local hasName = Game and Game.player and Game.player.name and Game.player.name ~= "NO NAME"
    
    if menu.gameStarted and hasName then
        table.insert(menu.buttons, {text = "Continue", action = "continue"})
    end
    
    -- ZMIANA: Rozdzielenie na New Game i Load World
    table.insert(menu.buttons, {text = "New Game", action = "new_game"})
    table.insert(menu.buttons, {text = "Load World", action = "load_world"})
    
    table.insert(menu.buttons, {text = "Options", action = "options"})
    table.insert(menu.buttons, {text = "Quit", action = "quit"})

    menu.selectedButton = math.min(menu.selectedButton, #menu.buttons)
end

-- Start menu (OK)
function menu:init(Game)
    menu:updateButtons(Game) 
    menu.buttonWidth = 200
    menu.buttonHeight = 50
    menu.buttonSpacing = 20
    menu.worldNameInput = "" 
    
    -- Inicjalizacja folderu worlds na starcie
    if not love.filesystem.getInfo("worlds") then
        love.filesystem.createDirectory("worlds")
    end
end

-- FUNKCJA: WZNAWIANIE GRY I PRZELICZANIE HUD
function menu:resumeGame(Game)
    Game.state = "playing"
    love.keyboard.setTextInput(false) 

    love.graphics.setFont(smallFont) 
    
    if Game.controls and Game.controls.refreshControls then
        Game.controls:refreshControls()
    end
    
    if type(Game.bars) == 'table' and Game.bars.recalculatePosition then
        Game.bars:recalculatePosition()
    end
    
    if type(Game.minimap) == 'table' and Game.minimap.recalculatePosition then
        Game.minimap:recalculatePosition(Game.map) 
    end
end

-- Rysowanie menu
function menu.draw(Game) 
    local screenWidth = love.graphics.getWidth()
    local screenHeight = love.graphics.getHeight()
    
    if Game.state == "menu" then
        menu:updateButtons(Game) 
    end

    -- Tło menu (zabezpieczenie przed czarnym ekranem)
    if Game.state ~= "playing" then
        -- Rysujemy ciemnoszare tło, żeby inputy były widoczne
        love.graphics.clear(0.15, 0.15, 0.17) 
    end

    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(largeFont) 
    
    if Game.state == "menu" then
        love.graphics.printf("TESTPROJECT", 0, 100, screenWidth, "center")
    end

    -- === RYSOWANIE POLA INPUTU (NICK) ===
    if Game.state == "nick_input" then 
        love.graphics.setFont(largeFont)
        love.graphics.printf("CREATE NEW CHARACTER", 0, 100, screenWidth, "center")

        love.graphics.setFont(inputFont) 
        local prompt = "Enter your name: " .. menu.playerNameInput .. (love.timer.getTime() % 1 < 0.5 and "|" or "")
        
        local inputX = screenWidth / 2 - 200
        local inputY = screenHeight / 2 - 30
        local inputW = 400
        local inputH = 60
        
        love.graphics.setColor(0.1, 0.1, 0.1, 1)
        love.graphics.rectangle("fill", inputX, inputY, inputW, inputH, 10)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("line", inputX, inputY, inputW, inputH, 10)

        love.graphics.printf(prompt, inputX + 10, inputY + 15, inputW - 20, "left")
        
        love.graphics.setFont(smallFont)
        love.graphics.printf("Press Enter to Confirm", inputX, inputY + 70, inputW, "center")
        return 
    end

    -- === RYSOWANIE POLA INPUTU (WORLD) ===
    if Game.state == "world_input" then 
        love.graphics.setFont(largeFont)
        love.graphics.printf("NAME YOUR WORLD", 0, 100, screenWidth, "center")

        love.graphics.setFont(inputFont) 
        local prompt = "World Name: " .. menu.worldNameInput .. (love.timer.getTime() % 1 < 0.5 and "|" or "")
        
        local inputX = screenWidth / 2 - 200
        local inputY = screenHeight / 2 - 30
        local inputW = 400
        local inputH = 60
        
        love.graphics.setColor(0.1, 0.1, 0.2, 1)
        love.graphics.rectangle("fill", inputX, inputY, inputW, inputH, 10)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("line", inputX, inputY, inputW, inputH, 10)

        love.graphics.printf(prompt, inputX + 10, inputY + 15, inputW - 20, "left")
        
        love.graphics.setFont(smallFont)
        love.graphics.printf("(This will create a new folder in AppData)", inputX, inputY + 70, inputW, "center")
        return 
    end
    
    -- === RYSOWANIE LISTY ŚWIATÓW (LOAD WORLD) ===
    if Game.state == "load_world" then
        love.graphics.setFont(largeFont)
        love.graphics.printf("SELECT WORLD", 0, 50, screenWidth, "center")
        
        local listX = screenWidth / 2 - 200
        local listY = 100
        local listW = 400
        local listH = screenHeight - 200
        
        -- Tło listy
        love.graphics.setColor(0.1, 0.1, 0.1, 0.8)
        love.graphics.rectangle("fill", listX, listY, listW, listH, 10)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("line", listX, listY, listW, listH, 10)
        
        if #menu.worldList == 0 then
            love.graphics.setFont(inputFont)
            love.graphics.printf("No worlds found.", listX, listY + 50, listW, "center")
        else
            love.graphics.setFont(inputFont)
            local itemHeight = 30
            for i, worldName in ipairs(menu.worldList) do
                local itemY = listY + 10 + (i - 1) * itemHeight
                
                -- Nie rysuj jeśli wychodzi poza ramkę
                if itemY < listY + listH - itemHeight then
                    if i == menu.selectedWorldIndex then
                        love.graphics.setColor(0.3, 0.6, 0.9, 0.6)
                        love.graphics.rectangle("fill", listX + 5, itemY, listW - 10, itemHeight)
                    end
                    
                    love.graphics.setColor(1, 1, 1)
                    love.graphics.print(worldName, listX + 15, itemY + 2)
                end
            end
        end
        
        love.graphics.setFont(smallFont)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf("Arrows/Mouse to Select | Enter to Load | Esc to Back", listX, listY + listH + 10, listW, "center")
        return
    end

    -- === PANEL USTAWIEŃ (DYNAMYCZNE WYSRODKOWANIE) ===
    local settingsX = screenWidth / 2 - SETTINGS_WIDTH / 2
    local settingsY = screenHeight / 2 - SETTINGS_HEIGHT / 2

    -- Panel ustawień (OK)
    if menu.settingsOpen then
        love.graphics.setFont(smallFont) 
        
        love.graphics.setColor(0,0,0,0.9)
        love.graphics.rectangle("fill", settingsX, settingsY, SETTINGS_WIDTH, SETTINGS_HEIGHT, 10, 10)
        love.graphics.setColor(1,1,1)
        love.graphics.rectangle("line", settingsX, settingsY, SETTINGS_WIDTH, SETTINGS_HEIGHT, 10, 10)
        love.graphics.setFont(smallFont)
        love.graphics.printf("Settings", settingsX, settingsY + 10, SETTINGS_WIDTH, "center")

        if menu.keySettingOpen then
            love.graphics.printf("Key Bindings: Esc - Back, Up/Down/WASD - Navigate, Enter/Space - Edit", settingsX + 20, settingsY + 30, SETTINGS_WIDTH-40, "left")
            local keyY = settingsY + 70
            keyNamesSorted = GetSortedKeyNames()

            for i, name in ipairs(keyNamesSorted) do
                local key = menu.keyBindings[name]
                local x = settingsX + 20
                local w = SETTINGS_WIDTH - 40
                local h = 20
                local keyTextX = settingsX + SETTINGS_WIDTH * 0.7 - 30 
                local keyTextW = 60

                if i == menu.keyBindingsSelected and not menu.editingKey then
                    love.graphics.setColor(0.1, 0.4, 0.7, 1) 
                    love.graphics.rectangle("fill", keyTextX - 5, keyY - 5, keyTextW + 10, h + 10)
                end

                if menu.editingKey == name then
                    love.graphics.setColor(0.9, 0.5, 0.1, 1)
                    love.graphics.printf("Press a new key for: "..name.."...", x, keyY, w, "left")
                    love.graphics.setColor(0.1, 0.9, 0.1, 1)
                    love.graphics.rectangle("fill", keyTextX, keyY, keyTextW, h)
                    love.graphics.setColor(1, 1, 1)
                    love.graphics.printf(string.upper(key), keyTextX, keyY + 5, keyTextW, "center")
                else
                    love.graphics.setColor(1, 1, 1)
                    love.graphics.printf(name, x, keyY, SETTINGS_WIDTH*0.4, "left") 

                    love.graphics.setColor(0.2, 0.2, 0.2, 1)
                    love.graphics.rectangle("fill", keyTextX, keyY, keyTextW, h)
                    love.graphics.setColor(1, 1, 1)
                    love.graphics.rectangle("line", keyTextX, keyY, keyTextW, h)
                    love.graphics.printf(string.upper(key), keyTextX, keyY + 5, keyTextW, "center")
                end
                keyY = keyY + h + 5
            end
            return
        end

        -- STANDARDOWE USTAWIENIA
        local volX, volY, volW, volH = settingsX+20, settingsY+70, SETTINGS_WIDTH-40, 15
        if menu.settingsSelected == 1 then
            love.graphics.setColor(0.9, 0.5, 0.1, 1)
            love.graphics.rectangle("line", volX - 5, settingsY+50 - 5, volW + 10, volY + volH - (settingsY+50) + 25)
            love.graphics.setColor(1,1,1)
        end
        love.graphics.printf("Volume: "..math.floor(menu.volume*100).."%", settingsX+20, settingsY+50, SETTINGS_WIDTH-40, "left")
        love.graphics.setColor(0.3,0.3,0.3)
        love.graphics.rectangle("fill", volX, volY, volW, volH)
        love.graphics.setColor(0.1,0.8,0.1)
        love.graphics.rectangle("fill", volX, volY, volW*menu.volume, volH)
        
        local fpsX, fpsY, fpsW, fpsH = settingsX+20, settingsY+130, SETTINGS_WIDTH-40, 15
        if menu.settingsSelected == 2 then
            love.graphics.setColor(0.9, 0.5, 0.1, 1)
            love.graphics.rectangle("line", fpsX - 5, settingsY+110 - 5, fpsW + 10, fpsY + fpsH - (settingsY+110) + 25)
            love.graphics.setColor(1,1,1)
        end
        local fpsText = menu.fpsLimit == "unlimited" and "Unlimited" or tostring(menu.fpsLimit)
        love.graphics.printf("FPS Limit: "..fpsText, settingsX+20, settingsY+110, SETTINGS_WIDTH-40, "left")
        love.graphics.setColor(0.3,0.3,0.3)
        love.graphics.rectangle("fill", fpsX, fpsY, fpsW, fpsH)
        local fpsBar = menu.fpsLimit == "unlimited" and fpsW or fpsW*(menu.fpsLimit/240)
        love.graphics.setColor(0.1,0.1,0.8)
        love.graphics.rectangle("fill", fpsX, fpsY, fpsBar, fpsH)

        local keySettingsX, keySettingsY, keySettingsW, keySettingsH = settingsX+20, settingsY+170, SETTINGS_WIDTH-40, 20
        if menu.settingsSelected == 3 then
            love.graphics.setColor(0.9, 0.5, 0.1, 1)
            love.graphics.rectangle("line", keySettingsX-5, keySettingsY-5, keySettingsW+10, keySettingsH+10)
            love.graphics.setColor(1,1,1)
        end
        love.graphics.setColor(0.4, 0.4, 0.4)
        love.graphics.rectangle("fill", keySettingsX, keySettingsY, keySettingsW, keySettingsH)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("line", keySettingsX, keySettingsY, keySettingsW, keySettingsH)
        love.graphics.printf("Key Bindings", keySettingsX, keySettingsY+5, keySettingsW, "center")

        love.graphics.setColor(1,1,1)
        love.graphics.printf("Arrow Keys / WASD: Navigate, Left/Right: Adjust, Enter: Select, Esc: Back", settingsX+20, settingsY+210, SETTINGS_WIDTH-40, "center")
        return
    end

    -- Rysowanie przycisków MENU GŁÓWNEGO
    love.graphics.setFont(smallFont)
    local startY = screenHeight / 2 - (#menu.buttons * (menu.buttonHeight + menu.buttonSpacing)) / 2
    for i, button in ipairs(menu.buttons) do
        local x = screenWidth / 2 - menu.buttonWidth / 2
        local y = startY + (i - 1) * (menu.buttonHeight + menu.buttonSpacing)

        local isPressed = (i == menu.selectedButton)
        if menu.isMouseDown and i == menu.selectedButton then
            isPressed = true
        end

        if isPressed then
            love.graphics.setColor(0.3, 0.6, 0.9)
        else
            love.graphics.setColor(0.2, 0.2, 0.2)
        end

        love.graphics.rectangle("fill", x, y, menu.buttonWidth, menu.buttonHeight, 10, 10)
        love.graphics.setColor(1, 1, 1)
        love.graphics.rectangle("line", x, y, menu.buttonWidth, menu.buttonHeight, 10, 10)
        love.graphics.printf(button.text, x, y + 15, menu.buttonWidth, "center")
    end
end

function menu:keypressed(key, Game) 
    local mappedKey = MapKey and MapKey(key) or key
    
    -- 1. Blokada dla Ustawień
    if menu.settingsOpen then
        if menu.keySettingOpen then
            if menu.editingKey then
                if key ~= "escape" then
                    menu.keyBindings[menu.editingKey] = key
                end
                menu.editingKey = nil
            else
                if mappedKey == "up" or key == "up" or mappedKey == "w" or key == "w" then
                    menu.keyBindingsSelected = math.max(1, menu.keyBindingsSelected - 1)
                elseif mappedKey == "down" or key == "down" or mappedKey == "s" or key == "s" then
                    menu.keyBindingsSelected = math.min(#GetSortedKeyNames(), menu.keyBindingsSelected + 1)
                elseif key == "return" or key == "kpenter" or key == "space" then
                    local keyNames = GetSortedKeyNames()
                    menu.editingKey = keyNames[menu.keyBindingsSelected]
                elseif key == "escape" then
                    menu.keySettingOpen = false
                end
            end
            return -- PRZERWIJ WYKONYWANIE
        end

        if key == "escape" then menu.settingsOpen = false end
        return -- PRZERWIJ WYKONYWANIE
    end

    -- 2. WPISYWANIE NICKU (Krok 1)
    if Game.state == "nick_input" then
        if key == "backspace" then
            local byteoffset = utf8.offset(menu.playerNameInput, -1)
            if byteoffset then
                menu.playerNameInput = string.sub(menu.playerNameInput, 1, byteoffset - 1)
            end
        elseif key == "return" or key == "kpenter" then
            if menu.playerNameInput == "" then menu.playerNameInput = "Player" end
            if Game.player then Game.player.name = menu.playerNameInput end
            Game.state = "world_input"
            menu.worldNameInput = "" 
        elseif key == "escape" then
            love.keyboard.setTextInput(false)
            love.keyboard.setKeyRepeat(false)
            Game.state = "menu"
        end
        return -- PRZERWIJ WYKONYWANIE
    end

    -- 3. WPISYWANIE NAZWY ŚWIATA (Krok 2 - To tutaj miałeś problem)
    if Game.state == "world_input" then
        if key == "backspace" then
            local byteoffset = utf8.offset(menu.worldNameInput, -1)
            if byteoffset then
                menu.worldNameInput = string.sub(menu.worldNameInput, 1, byteoffset - 1)
            end
        elseif key == "return" or key == "kpenter" then
            local enteredWorld = menu.worldNameInput
            if enteredWorld == "" then enteredWorld = "default_world" end
            
            -- Ustawienie nazwy świata i start
            if Game.dungeon and Game.dungeon.setWorldName then
                Game.dungeon.setWorldName(enteredWorld)
            end
            
            menu.gameStarted = true
            menu:updateButtons(Game) 
            love.keyboard.setKeyRepeat(false) -- Wyłączamy repeat dla samej gry
            menu:resumeGame(Game) 
        elseif key == "escape" then
             love.keyboard.setTextInput(false)
             love.keyboard.setKeyRepeat(false)
             Game.state = "menu"
        end
        return -- PRZERWIJ WYKONYWANIE (KRYTYCZNE!)
    end
    
    -- 4. Wybór świata (LOAD WORLD)
    if Game.state == "load_world" then
        if mappedKey == "up" or key == "up" then
            menu.selectedWorldIndex = math.max(1, menu.selectedWorldIndex - 1)
        elseif mappedKey == "down" or key == "down" then
            if #menu.worldList > 0 then
                menu.selectedWorldIndex = math.min(#menu.worldList, menu.selectedWorldIndex + 1)
            end
        elseif key == "return" or key == "kpenter" then
            if #menu.worldList > 0 then
                local selectedWorld = menu.worldList[menu.selectedWorldIndex]
                if Game.dungeon and Game.dungeon.setWorldName then Game.dungeon.setWorldName(selectedWorld) end
                menu.gameStarted = true
                menu:resumeGame(Game)
            end
        elseif key == "escape" then
            Game.state = "menu"
        end
        return -- PRZERWIJ WYKONYWANIE
    end

    -- 5. Nawigacja w Menu Głównym
    if mappedKey == "up" or key == "up" then
        menu.selectedButton = menu.selectedButton - 1
        if menu.selectedButton < 1 then menu.selectedButton = #menu.buttons end
    elseif mappedKey == "down" or key == "down" then
        menu.selectedButton = menu.selectedButton + 1
        if menu.selectedButton > #menu.buttons then menu.selectedButton = 1 end
    elseif key == "return" or key == "space" or key == "kpenter" then 
        local btn = menu.buttons[menu.selectedButton]
        if btn.action == "new_game" then
            Game.state = "nick_input" 
            menu.playerNameInput = ""
            love.keyboard.setTextInput(true)
            love.keyboard.setKeyRepeat(true) -- Włączamy repeat dla Backspace
        elseif btn.action == "load_world" then
            menu:refreshWorldList()
            Game.state = "load_world"
        elseif btn.action == "continue" then
            menu:resumeGame(Game) 
        elseif btn.action == "options" then
            menu.settingsOpen = true
        elseif btn.action == "quit" then
            love.event.quit()
        end
    end
end

-- Obsługa myszy / dotyku
function menu:mousepressed(x, y, button, Game) 
    if button == 1 then
        
        menu.isMouseDown = true 
        menu.lastPressTime = love.timer.getTime()
        
        local screenWidth = love.graphics.getWidth()
        local screenHeight = love.graphics.getHeight()
        local settingsX = screenWidth / 2 - SETTINGS_WIDTH / 2
        local settingsY = screenHeight / 2 - SETTINGS_HEIGHT / 2
        
        -- === Logika wprowadzania tekstu ===
        if Game.state == "nick_input" or Game.state == "world_input" then
            return
        end
        
        -- === Logika Load World ===
        if Game.state == "load_world" then
            local listX = screenWidth / 2 - 200
            local listY = 100
            local listW = 400
            local listH = screenHeight - 200
            
            -- Sprawdź czy kliknięto w element listy
            if x >= listX and x <= listX + listW and y >= listY and y <= listY + listH then
                local itemHeight = 30
                for i = 1, #menu.worldList do
                    local itemY = listY + 10 + (i - 1) * itemHeight
                    if y >= itemY and y <= itemY + itemHeight then
                        menu.selectedWorldIndex = i
                        return
                    end
                end
            end
            return
        end

        -- === Logika ustawień ===
        if menu.settingsOpen then
            if menu.keySettingOpen then
                local keyY = settingsY + 70
                local w = SETTINGS_WIDTH - 40
                local h = 20
                local keyX = settingsX + SETTINGS_WIDTH * 0.7 - 30 
                keyNamesSorted = GetSortedKeyNames()

                for i, name in ipairs(keyNamesSorted) do
                    if x >= keyX and x <= keyX + 60 and y >= keyY and y <= keyY + h then
                        menu.keyBindingsSelected = i
                        menu.editingKey = name
                        return
                    end
                    keyY = keyY + h + 5
                end
                return
            end

            local keySettingsX = settingsX+20
            local keySettingsY = settingsY+170
            local keySettingsW = SETTINGS_WIDTH-40
            
            if x >= keySettingsX and x <= keySettingsX + keySettingsW and y >= keySettingsY and y <= keySettingsY + 20 then
                menu.settingsSelected = 3
                return
            end

            local volX = settingsX + 20
            local volY = settingsY + 70
            local volW = SETTINGS_WIDTH-40
            local volH = 15
            if x >= volX and x <= volX + volW and y >= volY and y <= volY + volH then
                menu.volume = math.max(0, math.min(1, (x - volX)/volW))
                love.audio.setVolume(menu.volume)
                menu.settingsSelected = 1
                return
            end

            local fpsX = settingsX + 20
            local fpsY = settingsY + 130
            local fpsW = SETTINGS_WIDTH-40
            local fpsH = 15
            if x >= fpsX and x <= fpsX + fpsW and y >= fpsY and y <= fpsY + fpsH then
                local pos = (x - fpsX)/fpsW
                if pos > 0.98 then
                    menu.fpsLimit = "unlimited"
                else
                    menu.fpsLimit = math.floor(pos*240/5)*5
                end
                menu.settingsSelected = 2
                return
            end
            
            local settingsBoundaryX = settingsX
            local settingsBoundaryY = settingsY
            local settingsBoundaryW = SETTINGS_WIDTH
            local settingsBoundaryH = SETTINGS_HEIGHT
            if not (x >= settingsBoundaryX and x <= settingsBoundaryX + settingsBoundaryW and y >= settingsBoundaryY and y <= settingsBoundaryY + settingsBoundaryH) then
                menu.settingsOpen = false
                return 
            end
            return
        end

        -- === Logika menu głównego ===
        if Game.state == "menu" then 
            local startY = screenHeight / 2 - (#menu.buttons * (menu.buttonHeight + menu.buttonSpacing)) / 2

            for i, btn in ipairs(menu.buttons) do
                local bx = screenWidth / 2 - menu.buttonWidth / 2
                local by = startY + (i - 1) * (menu.buttonHeight + menu.buttonSpacing)

                if x >= bx and x <= bx + menu.buttonWidth and y >= by and y <= by + menu.buttonHeight then
                    menu.selectedButton = i
                    return
                end
            end
        end
    end
end


-- MOUSERELEASED (AKCJE)
function menu:mousereleased(x, y, button, Game)
    menu.isMouseDown = false
    
    if button == 1 then
        local pressDuration = love.timer.getTime() - menu.lastPressTime
        local isTap = pressDuration < PRESS_THRESHOLD 
        
        local screenWidth = love.graphics.getWidth()
        local screenHeight = love.graphics.getHeight()
        local settingsX = screenWidth / 2 - SETTINGS_WIDTH / 2
        local settingsY = screenHeight / 2 - SETTINGS_HEIGHT / 2

        -- === Wyjście z inputów po kliknięciu poza ===
        if (Game.state == "nick_input" or Game.state == "world_input") and isTap then
            local inputX = screenWidth / 2 - 200
            local inputY = screenHeight / 2 - 30
            local inputW = 400
            local inputH = 60
            
            if not (x >= inputX and x <= inputX + inputW and y >= inputY and y <= inputY + inputH) then
                love.keyboard.setTextInput(false)
                menu:updateButtons(Game) 
                Game.state = "menu" 
                return
            end
        end

        -- === Zatwierdzenie Load World po podwójnym kliknięciu lub tapnięciu ===
        if Game.state == "load_world" and isTap then
            local listX = screenWidth / 2 - 200
            local listY = 100
            local listW = 400
            local listH = screenHeight - 200
             -- Jeśli kliknięto poza listą, wyjdź
            if not (x >= listX and x <= listX + listW and y >= listY and y <= listY + listH) then
                Game.state = "menu"
                return
            else
                -- Jeśli kliknięto w element, załaduj go (prosta logika: kliknięcie wybiera, drugie w to samo miejsce mogłoby ładować, 
                -- ale tutaj zrobimy tak, że select + przycisk ENTER to standard, a kliknięcie myszką na przycisk "Load" (gdyby był)
                -- Tutaj dla uproszczenia: Kliknięcie wybiera. Żeby załadować myszką, trzeba by dodać przycisk "Load".
                -- Dodajmy: Kliknięcie w element wybiera go.
            end
        end

        -- === Logika Key Bindings ===
        if menu.settingsOpen and isTap then
            local keySettingsX = settingsX+20
            local keySettingsY = settingsY+170
            local keySettingsW = SETTINGS_WIDTH-40
            
            if x >= keySettingsX and x <= keySettingsX + keySettingsW and y >= keySettingsY and y <= keySettingsY + 20 then
                menu.settingsSelected = 3
                menu.keySettingOpen = true
                menu.keyBindingsSelected = 1
                return
            end
        end
        
        -- === Logika Przycisków Menu ===
        if Game.state == "menu" and isTap then 
            local startY = screenHeight / 2 - (#menu.buttons * (menu.buttonHeight + menu.buttonSpacing)) / 2

            for i, btn in ipairs(menu.buttons) do
                local bx = screenWidth / 2 - menu.buttonWidth / 2
                local by = startY + (i - 1) * (menu.buttonHeight + menu.buttonSpacing)

                if x >= bx and x <= bx + menu.buttonWidth and y >= by and y <= by + menu.buttonHeight and i == menu.selectedButton then
                    
                    if btn.action == "new_game" then
                        Game.state = "nick_input" 
                        menu.playerNameInput = ""
                        love.keyboard.setTextInput(true) 
                        return
                    elseif btn.action == "load_world" then
                        menu:refreshWorldList()
                        Game.state = "load_world"
                        return
                    elseif btn.action == "continue" then
                        menu:resumeGame(Game) 
                        return
                    elseif btn.action == "options" then
                        menu.settingsOpen = true
                        menu.settingsSelected = 1
                        return
                    elseif btn.action == "quit" then
                        love.event.quit()
                    end
                end
            end
        end
    end
end

-- Akcja po wybraniu przycisku klawiaturą
function menu:selectButton()
    local action = menu.buttons[menu.selectedButton].action
    return action
end

-- Obsługa wpisywania liter
function menu:textinput(t, Game) 
    if Game.state == "nick_input" and utf8.len(menu.playerNameInput) < PLAYER_NAME_MAX_LENGTH then
        menu.playerNameInput = menu.playerNameInput .. t
    elseif Game.state == "world_input" and utf8.len(menu.worldNameInput) < WORLD_NAME_MAX_LENGTH then
        menu.worldNameInput = menu.worldNameInput .. t
    end
end

menu.mousereleased = menu.mousereleased

return menu