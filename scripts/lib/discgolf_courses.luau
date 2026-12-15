-- Disc golf courses shipped with the mod (Vodka\scripts\lib\discgolf_courses.luau).
-- discgolf_course.luau loads this with require(). A course listed here is added to the game the first time it
-- loads; after that the player's own saved copy (built or changed in the course editor) is used.
-- Every time the script loads or the course editor closes, vise.log gets the whole set of courses as
-- "Disc golf: course file:" lines in this same layout, so the courses built in the game can be copied in here.
--
-- Layout:
-- return {
--     version = 1,
--     courses = {
--         {
--             name = "Lost Disc Ridge",
--             key = "c2",
--             holes = {
--                 { tee = { x = 0.000, y = 0.000, z = 0.000, heading = 0.0000 }, basket = { x = 0.000, y = 0.000, z = 0.000 } },
--             },
--         },
--     },
-- }
--
-- Lost Disc Ridge: Mike's 9-hole course on the hill (his saved "Course 2", from Vodka\scripts\.data\
-- discgolf_course.json, 2026-12-14 22:00). Par 29 (holes 8 and 9 are par 4). Mike named it 22:01.
-- key "c2" keeps the object ids it had as Course 2 (c2_basket1_1...), and lets his saved copy match this one,
-- so his saved "Course 2" is renamed rather than shown twice.
return {
    version = 1,
    courses = {
        {
            name = "Lost Disc Ridge",
            key = "c2",
            -- Phone map picture: discgolf\maps\c2.png, cut from Mike's map photo (02:50) and lined up from his vise.log:
            -- picture across = map[1] + map[2] * x, down = map[3] + map[4] * y (0 to 1).
            map = { 7.433907, 0.002236911, 13.272348, -0.001837543 },
            holes = {
                { par = 3, tee = { x = -3127.932, y = 6965.150, z = 138.439, heading = 0.0000 }, basket = { x = -3064.423, y = 6889.357, z = 129.623 } },
                { par = 3, tee = { x = -3083.314, y = 6872.944, z = 124.856, heading = 0.0000 }, basket = { x = -3002.897, y = 6821.282, z = 112.851 } },
                { par = 3, tee = { x = -3015.249, y = 6811.145, z = 112.649, heading = 0.0000 }, basket = { x = -2949.202, y = 6770.068, z = 114.124 } },
                { par = 3, tee = { x = -2991.220, y = 6753.220, z = 130.685, heading = 0.0000 }, basket = { x = -3040.501, y = 6791.698, z = 126.871 } },
                { par = 3, tee = { x = -3040.828, y = 6817.595, z = 122.664, heading = 0.0000 }, basket = { x = -3111.051, y = 6885.164, z = 134.379 } },
                { par = 3, tee = { x = -3137.519, y = 6890.462, z = 146.030, heading = 0.0000 }, basket = { x = -3081.406, y = 6960.175, z = 138.511 } },
                { par = 3, tee = { x = -3107.430, y = 6990.625, z = 138.084, heading = 0.0000 }, basket = { x = -3118.780, y = 7096.044, z = 126.375 } },
                { par = 4, tee = { x = -3140.913, y = 7073.251, z = 131.608, heading = 0.0000 }, basket = { x = -3250.648, y = 7148.894, z = 78.619 } },
                { par = 4, tee = { x = -3236.664, y = 7103.902, z = 122.241, heading = 0.0000 }, basket = { x = -3149.778, y = 7011.360, z = 136.968 } },
            },
        },
    },
}
