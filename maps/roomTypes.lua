local roomTypes = {
    las = {
        rouletteTickets = 3,
        size = "small",
        structures = {
            {name = "tree", anchor = "center"}
        },
    },

    kamieniolom = {
        rouletteTickets = 1,
        size = "small",
        structures = {
            {name = "rock", anchor = "random"},
            {name = "rock", anchor = "random"},
            {name = "rock", anchor = "random"},
        },
    },

    startRoom = {
        size = "large",
        structures = {}
    }

    --[[
    exampleRoom = {
        rouletteTickets = 0 - math.huge
        size = "large" / "small" / "medium"
        structures = {
            {
                name = "rock" / "tree",
                anchor = "center" /
                    "top" /
                    "bottom" /
                    "left" /
                    "right" /
                    "top-left" /
                    "top-right" /
                    "bottom-left" /
                    "bottom-right" /
                    "random"
            }
        }
    }
    ]]
}

return roomTypes