pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
-- dots and boxes --
-- global vars ------------------------------------------------------------------------------------

-- debug
debug = false
debug_p = nil

-- screen dimensions
scr_w = 128
scr_h = 128
scr_c = 64

-- screens
screens = nil
curr_screen = nil

-- board
board = nil
size = "small" -- starts small default -- large, medium, small
left_edge = nil
top_edge = nil
push_down_board = 7 

-- players
num_players = 2 -- starts 2 default -- 2,3,4
players = {}

-- clouds background
clouds = {}

-- game loop ------------------------------------------------------------------------------------
function _init()
    -- screens
    screens = nil
    curr_screen = nil

    -- board
    board = nil
    size = "small" -- starts small default -- large, medium, small
    left_edge = nil
    top_edge = nil

    -- players
    num_players = 2 -- starts 2 default -- 2,3,4
    players = {}

    -- clouds background
    clouds = {}
    init_clouds_background()
    screens = {
        start_screen = new_start_screen(), 
        player_cust_screen = new_player_cust_screen(),
        game_screen = new_game_screen(),
        options_screen = new_options_screen()
        }
    curr_screen = screens.start_screen
end

function _update60()
    update_clouds_background()
    curr_screen:update()
end

function _draw()
    cls()
    draw_clouds_background()
    draw_debug()
    curr_screen:draw()
end
-----------------------------------------------------------------------

-- "entities" ------------------------------------------------------------------------------------


function new_line(v1, v2, type)
    return {
        v1 = v1,
        v2 = v2,
        type = type,
        --num_placed = 0,

        --drawn = false,
        boxed = false,
        p_idx = nil,
        c = nil,

        draw = function(s)
            if (s.c == nil) return 
            local x1 = left_edge + (s.v1.x -1) * board.box_w
            local y1 = top_edge + (s.v1.y -1) * board.box_w
            local x2 = left_edge + (s.v2.x -1) * board.box_w
            local y2 = top_edge + (s.v2.y -1) * board.box_w
            rectfill(x1 -1, y1 -1, x2 +1, y2 +1, s.c)
            rect(x1 -2, y1 -2, x2 +1, y2 +1, col.drk_blu)
        end,
    }
end


function get_vertex_array(rows, cols)
    local res = {}
    for y = 1, rows + 1 do
        res[y] = {}
        for x = 1, cols + 1 do
            res[y][x] = {x = x, y = y, up = nil, down = nil, left = nil, right = nil}
        end
    end
    return res
end


function get_board_lines(vertices, cols, rows)
    -- first row, 2 h lines 
    -- second row, 3 v lines
    local res = {}
    for r = 1, rows do
        for c = 1, cols do
            local v1_h = vertices[r][c]
            local v2_h = vertices[r][c+1]
            local l_h = new_line(v1_h, v2_h, "h")
            add(res, l_h)
            v1_h.right = l_h
            v2_h.left = l_h
            -- if we are at last row of boxes, we need one more row of h lines
            if r == rows then 
                local v1_h = vertices[r+1][c]
                local v2_h = vertices[r+1][c+1]
                local l_h = new_line(v1_h, v2_h, "h")
                add(res, l_h)
                v1_h.right = l_h
                v2_h.left = l_h
            end

            local v1_v = vertices[r][c]
            local v2_v = vertices[r+1][c]
            local l_v = new_line(v1_v, v2_v, "v")
            add(res, l_v)
            v1_v.down = l_v
            v2_v.up = l_v
            -- if we are at last col of boxes, we need one more col of v lines
            if c == cols then 
                local v1_v = vertices[r][c+1] -- eg x,y = 1,1
                local v2_v = vertices[r+1][c+1]
                local l_v = new_line(v1_v, v2_v, "v")
                add(res, l_v)
                v1_v.down = l_v
                v2_v.up = l_v
            end
        end
    end
    return res
end


-- box calculation methods and helpers -----------------------------------------------
function has_box(boxes, target_v)
    for b in all(boxes) do
        if (b[1] == target_v) return true
    end
    return false
end

function calculate_points(boxes, box_v, p)
    if has_box(boxes, box_v) then return false end
    add(boxes, {box_v, p.col})
    p.score += 1 
    return true
end

function line_owner(gs, x, y, dir)
-- returns the player that drew a line, and bounds checks for edges
-- this is claude code, i didnt know you could do this "and" trick
    local row = gs.vertices[y]
    local v = row and row[x]
    local l = v and v[dir]
    return l and l.p_idx

end

function check_boxes(v, p_idx, gs)
    local p = players[p_idx]
    local boxes = gs.completed_boxes_vs
    local scored_res = false

    -- is the bottom left box completed?
    if check_this_box("bl", v, gs) then 
        -- then get its top left vertex
        local box_v = gs.vertices[v.y][v.x-1]
        -- give the player a point of there is a new completed box
        local scored = calculate_points(boxes, box_v, p)
        if scored then scored_res = true end
    end
    if check_this_box("tl", v, gs) then 
        local box_v = gs.vertices[v.y-1][v.x-1]
        local scored = calculate_points(boxes, box_v, p)
        if scored then scored_res = true end
    end
    if check_this_box("tr", v, gs) then 
        local box_v = gs.vertices[v.y-1][v.x]
        local scored = calculate_points(boxes, box_v, p)
        if scored then scored_res = true end
    end
    if check_this_box("br", v, gs) then 
        local box_v = gs.vertices[v.y][v.x]
        local scored = calculate_points(boxes, box_v, p)
        if scored then scored_res = true end
    end

    return scored_res
end

function check_this_box(quad, v, gs)
    local x, y = v.x, v.y
    local a, b, c, d
    if quad == "bl" then        -- v is the box's top-right corner
        b = line_owner(gs, x,   y+1, "left")
        c = line_owner(gs, x-1, y+1, "up")
        a = line_owner(gs, x,   y,   "down")
        d = line_owner(gs, x-1, y,   "right")
    elseif quad == "tl" then    -- v is the bottom-right corner
        a = line_owner(gs, x,   y,   "left")
        b = line_owner(gs, x-1, y,   "up")
        c = line_owner(gs, x-1, y-1, "right")
        d = line_owner(gs, x,   y-1, "down")
    elseif quad == "tr" then    -- v is the bottom-left corner
        a = line_owner(gs, x,   y,   "up")
        b = line_owner(gs, x,   y-1, "right")
        c = line_owner(gs, x+1, y-1, "down")
        d = line_owner(gs, x+1, y,   "left")
    elseif quad == "br" then    -- v is the top-left corner
        a = line_owner(gs, x,   y,   "right")
        b = line_owner(gs, x+1, y,   "down")
        c = line_owner(gs, x+1, y+1, "left")
        d = line_owner(gs, x,   y+1, "up")
    end
    return a != nil and b != nil and c != nil and d != nil
end
-------------------------------------------------------------


function new_line_cursor(gs, line)
    return{
        curr_line = line,
        curr_v = line.v1,
        c = col.drk_gry,


        lerpvx = left_edge,
        lerpvy = top_edge,

        draw = function(s)
            local off = 1
            local x1 = left_edge + (s.curr_line.v1.x -1) * board.box_w
            local y1 = top_edge + (s.curr_line.v1.y -1) * board.box_w
            local x2 = left_edge + (s.curr_line.v2.x -1) * board.box_w
            local y2 = top_edge + (s.curr_line.v2.y -1) * board.box_w

            -- is this the real vertex? why arent my lines matching up with it? -- fixed
            local v_x = left_edge + ((s.curr_v.x - 1) * board.box_w)
            local v_y = top_edge + ((s.curr_v.y - 1) * board.box_w)



            rectfill(v_x- 1, v_y-1 , v_x +off, v_y +off, players[gs.curr_p_idx].col)
            rect(x1 -off-1, y1 -off-1, x2 +off, y2 +off, col.lgt_gry)
            rect(x1 -off-2, y1 -off-2, x2 +off + 1, y2 +off + 1, s.c)


            s.lerpvx = lerp(s.lerpvx, v_x, 0.3)
            s.lerpvy = lerp(s.lerpvy, v_y, 0.3)
            sspr(5*8, 8*8, 6, 6, s.lerpvx-3, s.lerpvy-3)


            --sspr(5*8, 8*8, 6, 6, v_x-3, v_y-3)
            

        end,

        update = function(s)
            local v = s.curr_v

            if btnp(❎) then
                sfx(4)
                if s.curr_line.p_idx != nil then return end -- dont place on already drawn line

                --s.curr_line.num_placed += 1
                s.curr_line.p_idx = gs.curr_p_idx
                s.curr_line.c = players[gs.curr_p_idx].col

                local scored = check_boxes(s.curr_v, gs.curr_p_idx, gs)

                if scored then 
                    sfx(11)
                    return 
                end -- have another turn if you scored

                gs.curr_p_idx = get_new_wrap_idx(gs.curr_p_idx, #players, "forwards") -- otherwise go to next player

            end

            if btnp(➡️) then
                --sfx(10)
                if s.curr_line.type == "v" then
                    if v.right then s.curr_line = v.right end      -- rotate, if a line exists
                elseif v.x <= gs.cols then
                    s.curr_v = gs.vertices[v.y][v.x + 1]           -- slide
                    s.curr_line = s.curr_v.right or s.curr_v.left  -- last vertex has no right line
                end
            end

            if btnp(⬅️) then
                --sfx(10)                                                    
                if s.curr_line.type == "v" then
                    if v.left then s.curr_line = v.left end
                elseif v.x > 1 then
                    s.curr_v = gs.vertices[v.y][v.x - 1]
                    s.curr_line = s.curr_v.right
                end
            end

            if btnp(⬇️) then
                --sfx(10)          
                if s.curr_line.type == "h" then
                    if v.down then s.curr_line = v.down end
                elseif v.y <= gs.rows then
                    s.curr_v = gs.vertices[v.y + 1][v.x]
                    s.curr_line = s.curr_v.down or s.curr_v.up     -- bottom row has no down line
                end
            end

            if btnp(⬆️) then
                --sfx(10)
                if s.curr_line.type == "h" then
                    if v.up then s.curr_line = v.up end
                elseif v.y > 1 then
                    s.curr_v = gs.vertices[v.y - 1][v.x]
                    s.curr_line = s.curr_v.down
                end
            end
        end
    }
end


function box_scr_coords(bx, by)
    local sx = left_edge + (bx-1) * board.box_w
    local sy = top_edge + (by-1) * board.box_h
    return sx, sy
end

function draw_hatched_box(x, y, col)
    -- draws the top corner :)
    for i = 0, board.box_h, 3 do
        line(x+i, y, x, y+i, col)
    end
    -- draws the bottom corner :)
    for j = -1, board.box_w, 3 do
        line(x + board.box_w, y + j, x + j, y + board.box_w, col)
    end
end

function draw_completed_boxes(comp_bs)
    -- {vertex, player colour}
    for b in all(comp_bs) do
        local x,y = box_scr_coords(b[1].x, b[1].y)
        draw_hatched_box(x, y, b[2])
    end
end



function new_game_screen()
    return {
        lines = {},
        vertices = {},
        completed_boxes_vs = {},
        cols = nil,
        rows = nil,

        curr_p_idx = 1,
        --grid = nil,
        cursor = nil,
        init = function(s)
            board = new_board(size)
            s.cols = board.w/board.box_w
            s.rows = board.h/board.box_h

            s.vertices = get_vertex_array(s.rows, s.cols)
            s.lines = get_board_lines(s.vertices, s.cols, s.rows)

            left_edge = (scr_w - (s.cols*board.box_w)) /2
            top_edge = (scr_h - (s.rows*board.box_w)) /2 + push_down_board -- the plus 5 is a try, may need to revert
            s.cursor = new_line_cursor(s, s.lines[1])
        end,
        draw = function(s)

            

            local curr_p = players[s.curr_p_idx]

            board:draw()

            draw_completed_boxes(s.completed_boxes_vs)

            for l in all(s.lines) do
                l:draw()
            end

            -- player turn
            --draw_stationery_backround_clouds()
            --sspr(7*8, 0, 32, 24, 36, 2)
            for i = 0, 3 do
                local off = 0
                if i%2 == 0 then off = 1 end
                sspr(7*8, 0, 32, 24, 27 + 13*i, 6+off)
            end
            print_c("player "..curr_p.id.."'s turn!", scr_c, 15, curr_p.col)
            
            -- player scores -- thanks hen
            local thing = 128/#players
            local dist = thing/2.0
            local n = 0
            for p in all(players) do
                local p_score_text = "p" .. p.id ..":" .. p.score
                local p_score_width = (#p_score_text * 4) / 2 -- * 4 just to explicitly signify length of each character
                local pos = (thing * n) + dist - p_score_width
                sspr(4*8, 10*8, 16, 16, pos-8, 112)
                sspr(4*8, 10*8, 16, 16, pos-8 + 16, 112, 16, 16, true, false)
                print(p_score_text, pos, 117, p.col)
                n += 1
            end

            draw_dpad(100, 2)
            print("oPTIONS", 2, 6, col.drk_prp)
            print("(z)", 10, 13, col.drk_prp)

            s.cursor:draw()

        end,
        update = function(s)
            if btnp(4) then
                screens.options_screen = new_options_screen(false)
                curr_screen = screens.options_screen
            end
            s.cursor:update()
        end
    }
end


-- -- menu screens etc -- -- ----------------------------------------------------------------------------------------
function new_options_btn(y, txt_lines, action)
    return {
        y = y,
        txt = txt_lines,
        action = action,
        spr_n = 1,
        hlf_btn = 32,
        btn_spr_w = 4,
        update = function(s) 

        end,
        draw = function(s) 
            local bl1 = (scr_w/2)-s.hlf_btn
            local bl2 = scr_w/2
            spr(s.spr_n, bl1, s.y, s.btn_spr_w, s.btn_spr_w)
            spr(s.spr_n, bl2, s.y, s.btn_spr_w, s.btn_spr_w, true, false)
            print_c(s.txt[1], scr_w/2, s.y + 9, col.blk)
            if #s.txt > 1 then print_c(s.txt[2], scr_w/2, s.y + 15, col.blk) end
            if #s.txt > 2 then print_c(s.txt[3], scr_w/2, s.y + 21, col.blk) end
        end
    }
end

function new_options_screen(is_cust)
    --is_cust = false -- player customisation screen

    local btns_start_y = 35
    local btn_dist = 30
    local n_btns = 3 -- if cust, else 2?

    local btns = {}
    if is_cust then
        add(btns, new_options_btn(btns_start_y, {"BACK TO", "PLAYER COLOUR", "SELECTION"}, "player_cust"))
        add(btns, new_options_btn(btns_start_y + btn_dist, {"CLEAR COLOUR", "SELECTION"}, "clear selection"))
        add(btns, new_options_btn(btns_start_y + btn_dist*2, {"BACK TO", "START"}, "start"))
    end
    if not is_cust then 
        add(btns, new_options_btn(btns_start_y, {"BACK TO", "GAME"}, "game"))
        add(btns, new_options_btn(btns_start_y + btn_dist, {"BACK TO", "START"}, "start"))
        btns_start_y = 42 
        btn_dist = 35
        n_btns = 2
    end


    return{
        cursor = new_start_cursor(btns_start_y + 1),
        btns = btns,
        num_btns = n_btns,
        curr_btn_idx = 1,
        update = function(s)
            if btnp(❎) then
                
                local action = s.btns[s.curr_btn_idx].action

                if action == "player_cust" then
                    curr_screen = screens.player_cust_screen  -- back to same screen
                end
                if action == "game" then
                    curr_screen = screens.game_screen  -- back to same screen
                end
                if action == "start" then
                    _init() -- brand new game
                end
                if action == "clear selection" then
                    -- curr_screen = new_player_cust_screen() -- resets players
                    screens.player_cust_screen = new_player_cust_screen()
                    screens.player_cust_screen:init()           -- rebuilds players + colour options
                    curr_screen = screens.player_cust_screen
                end
            end
            if btnp(⬆️) then
                sfx(0)
                local new_idx = nil
            
                new_idx = get_new_wrap_idx(s.curr_btn_idx, s.num_btns, "backwards")
                s.curr_btn_idx = new_idx
                
                local new_y = s.btns[s.curr_btn_idx].y
                s.cursor:update(new_y)    
            end
            if btnp(⬇️) then
                sfx(0)

                local new_idx = nil
                
                new_idx = get_new_wrap_idx(s.curr_btn_idx, s.num_btns, "forwards")
                s.curr_btn_idx = new_idx
                
                local new_y = s.btns[s.curr_btn_idx].y
                s.cursor:update(new_y)   
            end
            s.cursor:update(s.btns[s.curr_btn_idx].y) 
        end,     

        draw = function(s)
            draw_clouds_background()
            draw_stationery_backround_clouds()
            print_c("oPTIONS", scr_c, 20, col.drk_prp)
            draw_dpad(100,2)

            s.cursor:draw()

            for b in all(s.btns) do
                b:draw()
            end

            
        end
    }
end


function new_player_cust_screen()
    col_w = 25 -- w of a col box
    col_p = 6 -- pad btwn col boxes
    return{
        ---curr_player = players[1],
        curr_player_idx = 1,
        col_opts = {
            new_col_opt(20, 46, col.pnk),
            -- new_col_opt(20 + col_w + col_p, 46, col.lgt_blu),
            new_col_opt(20 + col_w + col_p, 46, col.brn),
            new_col_opt(20 + col_w*2 + col_p*2, 46, col.ylw),
            new_col_opt(20, 77, col.lgt_grn),
            new_col_opt(20 + col_w + col_p, 77, col.org),
            new_col_opt(20 + col_w*2 + col_p*2, 77, col.red),
        },
        sel_col_idx = 1,
        cursor = new_player_cust_cursor(19,45),
        init = function(s)
            -- init, pop players
            players = {}
            for i = 1, num_players do
                add(players, new_player(i))
            end
        end,
        update = function(s)
            if btnp(4) then
                screens.options_screen = new_options_screen(true)
                curr_screen = screens.options_screen
            end
            if btnp(❎) then
                
                local curr_col = s.col_opts[s.sel_col_idx]
                if (curr_col.avail == false) return
                players[s.curr_player_idx].col = curr_col.c
                curr_col.avail = false

                local new_idx = s.curr_player_idx + 1
                if new_idx > #players then 
                    sfx(2)
                    sfx(9)
                    screens.game_screen:init()
                    curr_screen = screens.game_screen
                else 
                    sfx(3)
                    s.curr_player_idx = new_idx
                end
            end
            if btnp(⬆️) then
                sfx(0)
                local new_idx = nil
                for i = 1, 3 do
                    new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "backwards")
                    s.sel_col_idx = new_idx
                end
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)    
            end
            if btnp(⬇️) then
                sfx(0)
                local new_idx = nil
                for i = 1, 3 do
                    new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "forwards")
                    s.sel_col_idx = new_idx
                end
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)
            end
            if btnp(⬅️) then
                sfx(0)
                local new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "backwards")
                s.sel_col_idx = new_idx
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)
            end
            if btnp(➡️) then
                sfx(0)
                local new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "forwards")
                s.sel_col_idx = new_idx
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)
            end 
            s.cursor:update(s.col_opts[s.sel_col_idx]) 
        end,     
        draw = function(s)
            draw_clouds_background()

            draw_stationery_backround_clouds()

            print_c("pLAYER "..players[s.curr_player_idx].id .. "/"..#players, scr_c, 16, col.drk_prp)
            print_c("select your colour", scr_c, 25, col.pnk)

            --rectfill(14, 40, 113, 108, col.drk_blu)

            for c in all(s.col_opts) do
                c:draw()
            end

            draw_dpad(100, 2)
            print("oPTIONS", 2, 6, col.drk_prp)
            print("(z)", 10, 13, col.drk_prp)
            --print_c("press (Z) to continue", scr_c, 120, col.drk_prp)

            s.cursor:draw()
            
        end
    }
end

function draw_dpad(x, y)
    --⬅️➡️⬆️⬇️❎▥
    local w = 6
    local h = 4
    local pad = 2

    print("⬆️", x + w + pad, y, col.drk_prp)
    print("⬇️", x + w + pad, y + h*2 + pad*2, col.drk_prp)
    print("⬅️", x, y + h + pad, col.drk_prp)
    print("➡️", x + 2*w + pad*2, y + h + pad, col.drk_prp)

    print("❎", x + w + pad, y + h + pad, col.drk_prp)
end

function new_player(id)
    return{
        id = id,
        col = col.red,
        score = 0
    }
end

function new_player_cust_cursor(x, y)
    return{
        x = x,
        y = y,
        w = 26,
        draw = function(s)
            -- rect(s.x, s.y, s.x+s.w, s.y+s.w, col.blk)
            -- rect(s.x-1, s.y-1, s.x+s.w+1, s.y+s.w+1, col.blk)
            local u = 8
            local w = 20
            local h = 16

            -- left
            local lsx = 96
            local lsy = 0
            local loffx = -4
            local loffy = -5
            sspr(lsx, lsy,          w, h,   s.x + loffx,    s.y + loffy) -- top left corner
            sspr(lsx, lsy + u,      w, h,   s.x + loffx,    s.y + loffy + u) -- left middle
            sspr(lsx, lsy + (2*u),  w, h,   s.x + loffx,    s.y + loffy + (2*u) + 5 ) -- bottom left corner
        
            -- right
            local rsx = 112
            local rsy = 0
            local roffx = 16
            sspr(rsx, rsy,          w, h, s.x + roffx, s.y +loffy)
            sspr(rsx, rsy + u,      w, h, s.x + roffx, s.y +loffy + u)
            sspr(rsx, rsy + (2*u),  w, h, s.x + roffx, s.y +loffy + (2*u) + 5)

        
        end,
        update = function(s, curr_col)
            s.x = lerp(s.x, curr_col.x -1, 0.2)
            s.y = lerp(s.y, curr_col.y -1, 0.2)
        end
    }
end

function new_col_opt(x, y, c)
    return{
        x = x,
        y = y,
        c= c,
        avail = true,
        w = 25,
        draw = function(s)
            rectfill(s.x, s.y, s.x+s.w, s.y+s.w, s.c)
            if s.avail == false then
                line(s.x, s.y, s.x+s.w, s.y+s.w, col.drk_gry)
                -- selected col
            end
        end
    }
end

function new_start_screen()
    return {
        id = "start",
        cursor = new_start_cursor(42),
        -- btns = {new_start_btn(40, "board size", {"small", "medium", "large"}), 
        --         new_start_btn(80, "players", {"2", "3", "4"})},
        btns = {new_start_btn(34, "bOARD sIZE", {"small", "medium", "large"}), 
        new_start_btn(72, "pLAYERS", {"2", "3", "4"})},
        sel_btn_idx = 1,

        update = function(s)
            if btnp(❎) then
                sfx(2)
                sfx(9)
                screens.player_cust_screen:init()
                curr_screen = screens.player_cust_screen
            end
            if btnp(⬆️) then
                sfx(0)
                s.sel_btn_idx = get_new_wrap_idx(s.sel_btn_idx, #s.btns, "backwards")
                s.cursor:update(s.btns[s.sel_btn_idx].y)
            end
            if btnp(⬇️) then
                sfx(0)
                s.sel_btn_idx = get_new_wrap_idx(s.sel_btn_idx, #s.btns, "forwards")
                s.cursor:update(s.btns[s.sel_btn_idx].y)
            end
            if btnp(⬅️) then
                sfx(1)
                local curr_btn = s.btns[s.sel_btn_idx]
                local new_idx = get_new_wrap_idx(curr_btn.opts_idx, #curr_btn.opts, "backwards")
                curr_btn.opts_idx = new_idx
                curr_btn:update()
            end
            if btnp(➡️) then
                sfx(1)
                local curr_btn = s.btns[s.sel_btn_idx]
                local new_idx = get_new_wrap_idx(curr_btn.opts_idx, #curr_btn.opts, "forwards")
                curr_btn.opts_idx = new_idx
                curr_btn:update()
            end   

            s.cursor:update(s.btns[s.sel_btn_idx].y)

        end,
        
        draw = function(s)
            local bh = 30
            local bl = 30
            local bw = scr_w - (2*bl)
            local br = bl + bw

            draw_clouds_background()

            -- cursor
            s.cursor:draw()

            -- logo - to change
            --print_c("dots & boxes !! :)", scr_w/2, 10, col.pnk)
            draw_logo(4, 4) -- 4 10
            
            -- buttons
            for b in all(s.btns) do
                b:draw()
            end
            print_c("press ❎ to continue", scr_c + 7, 116, col.drk_prp)

            draw_dpad(5, 110)
        end
    }
end

function new_start_cursor(y)
    return {
        x = 0, --scr_c - 50,
        y = y, --40 + 2,
        w = scr_w,
        h = 28,
        draw = function(s)
            local u = 8
            local w = 16
            local h = 16

            -- left
            local lsx = 96
            local lsy = 0
            local loffx = 12
            local loffy = -5
            sspr(lsx, lsy,          w, h,   s.x + loffx,    s.y + loffy) -- top left corner
            sspr(lsx, lsy + u,      w, h,   s.x + loffx,    s.y + loffy + u) -- left middle
            sspr(lsx, lsy + (2*u),  w, h,   s.x + loffx,    s.y + loffy + (2*u) + 5 + 1) -- bottom left corner

            local lenght_mod = 0
            -- middle top
            local mx = 105
            local mty = 0
            sspr(mx, mty, w + lenght_mod, h, s.x + (loffx+2*u),             s.y +loffy)
            sspr(mx, mty, w + lenght_mod, h, s.x + (loffx+2*u) + (u)   + 2, s.y +loffy)
            sspr(mx, mty, w + lenght_mod, h, s.x + (loffx+2*u) + (3*u) + 2, s.y +loffy)
            sspr(mx, mty, w + lenght_mod, h, s.x + (loffx+2*u) + (5*u) + 2, s.y +loffy)
            sspr(mx, mty, w,     h, s.x + (loffx+2*u) + (7*u) + 2, s.y +loffy)

            -- -middle bottom
            local mby = 16
            local mboffy = 6
            sspr(mx, mby, w + lenght_mod, h, s.x + (loffx+2*u),               s.y +loffy + (2*u) + mboffy)
            sspr(mx, mby, w + lenght_mod, h, s.x + (loffx+2*u) + (u)   + 2,   s.y +loffy + (2*u) + mboffy)
            sspr(mx, mby, w + lenght_mod, h, s.x + (loffx+2*u) + (3*u) + 2,   s.y +loffy + (2*u) + mboffy)
            sspr(mx, mby, w + lenght_mod, h, s.x + (loffx+2*u) + (5*u) + 2,   s.y +loffy + (2*u) + mboffy)
            sspr(mx, mby, w,     h, s.x + (loffx+2*u) + (7*u) + 2,   s.y +loffy + (2*u) + mboffy)

            -- right
            local rsx = 112
            local rsy = 0
            local roffx = 100
            sspr(rsx, rsy,          w, h, s.x + roffx, s.y +loffy)
            sspr(rsx, rsy + u,      w, h, s.x + roffx, s.y +loffy + u)
            sspr(rsx, rsy + (2*u),  w, h, s.x + roffx, s.y +loffy + (2*u) + mboffy)

        end,
        update = function(s, btn_y)
            --s.y = btn_y + 2
            --while s.y > btn_y + 2 do
            local off = 2
            -- if btn_y > 50 then off = 3 end -- tryna fix an offset bug on btm btn
            s.y = lerp(s.y, btn_y + off, 0.3)
           --end
        end
    }
end

function new_start_btn(y, txt, opts)
    return {
        y = y,
        txt = txt,
        opts = opts,
        opts_idx = 1,
        spr_n = 1,
        hlf_btn = 32,
        btn_spr_w = 4,
        update = function(s) 
            -- a bit scuffed but oh well 
            if s.txt == "bOARD sIZE" then 
                size = s.opts[s.opts_idx]
                debug_p = size
            end
            if s.txt == "pLAYERS" then 
                num_players = tonum(s.opts[s.opts_idx])
                --add(debug, num_players)
            end
        end,
        draw = function(s) 
            local bl1 = (scr_w/2)-s.hlf_btn
            local bl2 = scr_w/2
            spr(s.spr_n, bl1, s.y, s.btn_spr_w, s.btn_spr_w)
            spr(s.spr_n, bl2, s.y, s.btn_spr_w, s.btn_spr_w, true, false)
            print_c(s.txt, scr_w/2, s.y + 9, col.blk)
            -- options
            print_c(s.opts[s.opts_idx], scr_w/2, s.y + 19, col.drk_blu)
            -- arrows
            -- 2 * 8 = 16 w arrow
            local arw = 16
            spr(5, bl1 - arw, s.y + 8, 2, 2)
            spr(5, bl2 + s.hlf_btn, s.y + 8, 2, 2, true, false)
        end
    }
end

-- function new_cell()
--     return {
--         id = id,
--         l = false,
--         r = false, 
--         t = false,
--         b = false,
--         claimer = nil,
--         draw = function(s, drwr)

--         end
--     }
-- end

function new_board(size)
    local bw = 10
    local bh = 10
    -- large is default size
    local xf = 14
    local yf = 24 + push_down_board--+ 5--i think it shlould use top edge?... using plus five... may need to revert
    local wf = 100
    local hf = 80 

    local dec = 0 -- how many boxes to decreas large size by on all sides
    if (size == "small") dec = 2
    if (size == "medium") dec = 1
    xf = xf + dec*bw
    yf = yf + dec*bh
    wf = wf - dec*2*bw -- -dec will just make it to the end of og width, so -dec again to shrink centred
    hf = hf - dec*2*bh

    return {
        x = xf,
        y = yf,
        w = wf,
        h = hf,
        box_w = bw,
        box_h = bh,
        draw = function(s)

            rect(s.x-1, s.y-1, s.x+s.w, s.y+s.h, col.drk_blu)
            rect(s.x-2, s.y-2, s.x+s.w + 1, s.y+s.h + 1, col.drk_blu)
            --rect(s.x-5, s.y-5, s.x+s.w+5, s.y+s.h+5, col.drk_blu)
            for i = 0, (s.w/s.box_w) - 1 do
                for j = 0, (s.h/s.box_h) - 1 do 
                    sspr(8*8, 8*8, 10, 10, s.x + i * s.box_w, s.y + j * s.box_h)
                    -- rect(
                    --     s.x + i * s.box_w, 
                    --     s.y + j * s.box_h, 
                    --     s.x + i * s.box_w + s.box_w, 
                    --     s.y + j * s.box_h + s.box_h,
                    --     col.drk_blu)
                end
            end
            for i = 0, (s.w/s.box_w) do
                for j = 0, (s.h/s.box_h) do 
                    -- circ(
                    --     s.x + i * s.box_w, 
                    --     s.y + j * s.box_h, 
                    --     1,
                    --     col.ylw
                    -- )
                end
            end
        end
    }
end

----  pretties ----

function draw_logo(x, y)
    local d = {sx = 0, sy = 4*8, sw = 16*8, sh = 4*8}
    sspr(d.sx, d.sy, d.sw, d.sh, x, y)
end

function init_clouds_background()
    local s1x = 56
    local s1y = 0
    local s1w = 32
    local s1h = 24

    local s2x = 0
    local s2y = 64
    local s2w = 32
    local s2h = 24
    clouds = {
        new_cloud(20, 20, s1x, s1y, s1w, s1h), 
        new_cloud(80, 40, s1x, s1y, s1w, s1h),
        new_cloud(60, 40, s1x, s1y, s1w, s1h),
        new_cloud(40, 60, s1x, s1y, s1w, s1h),
        -- new_cloud(100, 80, s1, s1x, s1y, s1w, s1h),
        -- new_cloud(120, 120, s1, s1x, s1y, s1w, s1h),
        -- new_cloud(130, 10, s1, s1x, s1y, s1w, s1h),
        new_cloud(100, 80, s2x, s2y, s2w, s2h),
        new_cloud(120, 120, s2x, s2y, s2w, s2h),
        new_cloud(130, 10, s2x, s2y, s2w, s2h),
    } --new_cloud(60, 60, spr2, w, h)}
end

function draw_clouds_background()
    cls(col.lgt_blu)
    for c in all(clouds) do
        sspr(c.sx, c.sy, c.sw, c.sh, c.x, c.y)
    end
end

function update_clouds_background()
    for c in all(clouds) do
        if c.x < 0 - c.sw then 
            c.x = scr_w
            local newy = rnd(scr_h-c.sh)
            c.y = newy
        end
        c.x -= 0.15 * c.spd
    end
end

function new_cloud(x, y, sx, sy, sw, sh)
    return{
        x = x,
        y = y,
        sx = sx,
        sy = sy,
        sw = sw,
        sh = sh,
        spd = rnd(1.5 - 0.5) + 0.5
    }
end

function draw_stationery_backround_clouds()
    -- stationary bg clouds
    sspr(7*8, 0, 32, 24, 36, 7)
    sspr(7*8, 0, 32, 24, 50, 6)
    sspr(7*8, 0, 32, 24, 62, 9)
    for i = 0, 3 do
        local off = 0
        if i%2 == 0 then off = 2 end
        sspr(7*8, 0, 32, 24, 20 + 20*i, 16+off)
    end
end

-- util ------------------------------------------------------------------------------------

function lerp(a, b, t)
    if abs(b - a) < 0.5 then return b end -- snap to target if close enough, avoid being off
    return a + (b - a) * t
end

function contains(list, item)
    for v in all(list) do
        if (v == item) return true
    end
    return false
end

function thick_line(pxs, x, y, c, lrtp)
    -- num pxls thick, xy, col, side
    -- for l r t b lines of a box from top left corner
    local w = board.box_w
    local half_pxs = pxs/2
    for i = -half_pxs, half_pxs do

        if (lrtp == "l") line(x+i, y+i,     x+i, y+i+w,     c)
        if (lrtp == "r") line(x+i+w, y+i,   x+i+w, y+i+w,   c)
        if (lrtp == "t") line(x+i, y+i,     x+i+w, y+i,     c)
        if (lrtp == "b") line(x+i, y+i+w,   x+i+w, y+i+w,   c)
    
        --line(x1+i, y1+i, x2+i, y2+i, c)
    end   
end 

function get_new_wrap_idx(curr_i, table_size, dir)
    local new_i = curr_i
    if dir == "backwards" then
        new_i = curr_i - 1
        if (new_i <= 0) new_i = table_size 
    elseif dir == "forwards" then
        new_i = curr_i + 1
        if (new_i > table_size) new_i = 1 
    end
    return new_i
end

function print_c(txt, x, y, col)
    local w = #txt *4 
    print(txt, x - (w/2), y, col)
end

col = {
    blk = 0,
    drk_blu = 1,
    drk_prp = 2,
    drk_grn = 3,
    brn = 4,
    drk_gry = 5,
    lgt_gry = 6,
    wht = 7,
    red = 8,
    org = 9,
    ylw = 10,
    lgt_grn = 11,
    lgt_blu = 12,
    ind = 13,
    pnk = 14,
    crm = 15
}

function draw_debug()
    if (debug != true) return

    -- grid
    local offx = 6
    local offy = 6
    local b = 10
    for i = 0, scr_w do
        for j = 0, scr_h do
            rect(0 - offx + b*i, 0 - offy + b*j, 0 - offx + b*i + b, 0 - offy + b*j + b, col.ind)
        end
    end
    
    print(debug_p, 5, 5, col.red)
    
end


__gfx__
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000007777700000000000000000000000005555555555555555555555500000
00700700000000000000000000000000000000000000000000022000000000000007777777777700000000000000000000556666666666666666666666655500
000770000000000000000000000000000000000000000000022ee200000000000077777777777770000000000000000005660000000000000000000000066650
0007700000000022222222222222222222222222000000022eeee200000000000777777777777777000000000000000005606666666666666666666666600650
00700700000022222222222222222222222222220000022eee7ee200000000007777777777777777700000000000000005606555555555555555555555566065
00000000000022eeeeeeeeeeeeeeeeeeeeeeeeee00002ee77eeee200000007777777777777777777770000000000000056065000000000000000000000056065
0000000000022e7777e7eeeeeeeeeeeeee7777770002e7eeeeeee200000077777777777777777777777000000000000056065007707770000070007770056065
0000000000022e7eeeeeeeeeeeeeeeeeeeeeeeee0002eeeeeeeee200000777777777777777777777777777000000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee00002eeeeeeee200000777777777777777777777777777700000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000022eeeeee200000777777777777777777777777777770000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee000000022eeee200007777777777777777777777777777777000000056065000000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee00000000022ee200077777777777777777777777777777777000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000022000777777777777777777777777777777777000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000677777777777777777777777777777777000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000777777777777777777777777777777766000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000677777777777777777777777777777660000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000667777777777777666667766666666600000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000066666777766667666666666666666000000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000666666666666600666660000000000000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000006666666660000000000000000000000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000056065000000000000000000000056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000056065070000000000000000007056065
0000000000022eeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000056065007700707700000770770056065
00000000000022eeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000056065000000000000000000000056065
00000000000022222222222222222222222222220000000000000000000000000000000000000000000000000000000056066555555555555555555555560650
00000000000000222222222222222222222222220000000000000000000000000000000000000000000000000000000005600666666666666666666666660650
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000005666000000000000000000000006650
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000555666666666666666666666665500
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000555555555555555555555550000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00222222222000000000000000002000000000000000000000000000000000000022222222200000000000000000000000000000000000000000000000000000
02ee1eee1ee20000000000000002e200000000000000000055555500000000000211111111120000000000000000000000000000000000000000000000000000
021eee1eee1e2000000000000002e20000000000000000057766665000000000021e1e1e1e1e2000000000000000000000000000000000000000000000000000
02ee222222eee200000000000002e200000000000000005766555665000000000211222222111200000000000000000000000000000000000000000000000000
02e12000002e1200000000000002e20000000000000000576500056500000000021e2000002e1200000000000000000000000000000000000000000000000000
02ee2000002ee200000000000002e200000222220000005665000566500000000211200000211200000000000000000000000000000000002222200000000000
021e20000021e200000000000002e200002eeeee200000576500056650000000021e2000022e120000000000022000000022000000000002eeeee20000000000
02ee2000002ee20000222200002eee2002ee2222e200005665000566500000000211222221112000002222002ee2000002ee20022220002ee2222e2000000000
02e12000002e120002eeee2002eeeee202ee2220200000056655566500000000021e1e1e1e12000002eeee2002ee20002ee2002eeee2002ee222020000000000
02ee2000002ee2002ee22ee20022e220002eeee200000000566566500000000002111111111120002ee22ee2002ee202ee2002ee22ee2002eeee200000000000
021e20000021e202ee2002ee2002e200000222ee200000000566650000000000021e22222e1e1202ee2002ee2002ee2ee2002ee2222ee200222ee20000000000
02ee2000002ee202e200002e2002e2000000002ee200000005676550000000000211200002211202e200002e20002eee20002eeeeeeee2000002ee2000000000
02e12000002e1202e200002e2002e20000000022e20000005776566500000000021e2000002e1202e200002e20002eee20002ee22222200000022e2000000000
02ee222222eee202ee2002ee2002e20000220002e200000576650566500550000211222222111202ee2002ee2002ee2ee2002ee20000000220002e2000000000
021ee1eee1ee20002ee22ee20002ee2002ee222ee20000576650005665566500021e1e1e1e1e20002ee22ee2002ee202ee2002ee2222202ee222ee2000000000
002eeee1eee2000002eeee2000002ee2022eeeee200005766500000566666500002111111112000002eeee2002ee20002ee2002eeeee2022eeeee20000000000
00022222222000000022220000000220002222220000057650000000566550000002222222200000002222002ee2000002ee2002222200022222200000000000
00000000000000000000000000000000000000000000056650000000566650000000000000000000000000000220000000220000000000000000000000000000
00000000000000000000000000000000000000000000057650000005665665000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000005665000056650566500000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000005665555566500056650000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000566666665000005650000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000055555550000000550000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000500000055000000000000000000001111111111000000000000000000000000000000000000000000000000000000
00000000000077777777000000000000005650000566500000000000000000001111111111000000000000000000000000000000000077777770000000000000
00000000000777777777777000000000056c65005670650000000000000000001100000011000000000000000000000000000000007777777777700000000000
00000000007777777777777700000000056c65005600650000000000000000001100000011000000000000000000000000000000777777777777777000000000
00000000777777777777777770000000056c65000566500000000000000000001100000011000000000000000000000000000007777777777777777700000000
00000007777777777777777777770000056c65000055000000000000000000001100000011000000000000000000000000000007777777777777777700000000
00000077777777777777777777777000056c65000000000000000000000000001100000011000000000000000000000000000077777777777777777777700000
00077777777777777777777777777000056c65000000000000000000000000001100000011000000000000000000000000000077777777777777777777770000
00777777777777777777777777777000000000000000000000000000000000001111111111000000000000000000000000077777777777777777777777777000
07777777777777777777777777777700000000000000000000000000000000001111111111000000000000000000000000777777777777777777777777777000
06777777777777777777777777777700000000000000000000000000000000000000000000000000000000000000000007777777777777777777777777777000
00677777777777777777777777777600000000000000000000000000000000000000000000000000000000000000000007777777777777777777777777777000
00666777777777777777777777766600000000000000000000000000000000000000000000000000000000000000000007777777777777777777777777777000
00066677777777666666777777666600000000000000000000000000000000000000000000000000000000000000000006677777667777777777777777766000
00006667777776666666677766660000000000000000000000000000000000000000000000000000000000000000000000667776666777777777777766666000
00000666666666666666666666600000000000000000000000000000000000000000000000000000000000000000000000066666666677777777776666600000
00000066666666000006666660000000000000000000000000000000000000000000000000000000000000000000000000000666600666677776666660000000
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000066666666666600000000
00000000000000000000000000000000000000000777777700000000000000000000000000000000000000000000000000000000000006666666666000000000
00000000000000000000000000000000000000077777777700000000000000000000000000000000000000000000000000000000000000066666600000000000
00000000000000000000000000000000000077777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000777777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000007777777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000007777777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000007777777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000677777777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000066667777777700000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000006666666666600000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000000000000000000000000000000666666600000000000000000000000000000000000000000000000000000000000000000000000000000000
__sfx__
000400001375018750157002d1002a100271002910000100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100001000010000100
0004000015750117501f7002170000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700
000800001d7501d750187501875024750247500070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700
000400001d75015750217500070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700007000070000700
000500001875021750000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
011000000c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500c7500e7500e7500e7500e7500e7500e7500e7500e7501375013750137501375013750137501375013750
001000001005010750107501075010750107501075010750107501075010750107501075010750107501075010750107501075010750107501075010750107501075010750107501075010750107501075010750
001000001305013750137501375013750137501375013750137501375013750137501375013750137501375011750117501175011750117501175011750117501575015750157501575015750157501575015750
001000001705017750177501775017750177501775017750157501575015750157501575015750157501575015750157501575015750157501575015750157500c7500c7500c7500c7500c7500c7500c7500c750
001000000262005620000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000600000075000600000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000500001a75021750267302d7202d70031700367003d7001d7001070021700367001d7003b70023700007000c700157002970032700307001b700027002b7001e70018700107000d7000c7000c7000000000000
__music__
02 05060708
00 01424344

