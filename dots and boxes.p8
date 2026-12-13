pico-8 cartridge // http://www.pico-8.com
version 42
__lua__
-- dots and boxes --
-- global vars ------------------------------------------------------------------------------------

-- debug
debug = true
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

-- players
num_players = 2 -- starts 2 default -- 2,3,4
players = {}

-- game loop ------------------------------------------------------------------------------------
function _init()
    screens = {
        start_screen = new_start_screen(), 
        player_cust_screen = new_player_cust_screen(),
        game_screen = new_game_screen()
        }
    curr_screen = screens.start_screen
end

function _update60()
    curr_screen:update()
end

function _draw()
    cls()
    draw_debug()
    curr_screen:draw()
end
-----------------------------------------------------------------------

-- "entities" ------------------------------------------------------------------------------------

-- all of the new functions will go here
function new_line(v1, v2, type)
    return {
        v1 = v1,
        v2 = v2,
        type = type,
        num_placed = 0,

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

function has_box(boxes, target_v)
    for b in all(boxes) do
        if (b[1] == target_v) return true
    end
    return false
end

function calculate_points(boxes, box_v, p)
    if has_box(boxes, box_v) then return end
    add(boxes, {box_v, p.col})
    p.score += 1 
end

function line_owner(gs, x, y, dir)
-- returns the player that drew a line, and bounds checks for edges

-- this is claude code, i didnt know you could do this "and" trick
    local row = gs.vertices[y]
    local v = row and row[x]
    local l = v and v[dir]
    return l and l.p_idx

end

-- i made a massive lapse in judgement... the box doesnt need all lines to be the same player
function check_boxes(v, p_idx, gs)
    local p = players[p_idx]
    local boxes = gs.completed_boxes_vs

    -- is the bottom left box completed?
    if check_this_box("bl", v, gs) then 
        -- then get its top left vertex
        local box_v = gs.vertices[v.y][v.x-1]
        -- give the player a point of there is a new completed box
        calculate_points(boxes, box_v, p)
    end
    if check_this_box("tl", v, gs) then 
        local box_v = gs.vertices[v.y-1][v.x-1]
        calculate_points(boxes, box_v, p)
    end
    if check_this_box("tr", v, gs) then 
        local box_v = gs.vertices[v.y-1][v.x]
        calculate_points(boxes, box_v, p)
    end
    if check_this_box("br", v, gs) then 
        local box_v = gs.vertices[v.y][v.x]
        calculate_points(boxes, box_v, p)
    end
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

-- function check_this_box(quad, v, p_idx, gs)
--     -- will need to check that its not in completed
--     if quad == "bl" then
--         --   -v 
--         -- |  |
--         --   -

--         -- store if the lines have been drawn by a player
--         local down = v.down.p_idx
--         local left = gs.vertices[v.y+1][v.x].left.p_idx
--         local up = gs.vertices[v.y+1][v.x-1].up.p_idx
--         local right = gs.vertices[v.y][v.x-1].right.p_idx

--         return down != nil and left != nil and up != nil and right != nil -- aka there is a full box here



--         -- if (down != nil and left != nil and up != nil and right != nil) then
--         --     return down.p_idx == p_idx and left.p_idx == p_idx and up.p_idx == p_idx and right.p_idx == p_idx 
--         -- end
--         -- return false

--         -- local down = v.down.p_idx == p_idx
--         -- local left = gs.vertices[v.x][v.y+1].left.p_idx == p_idx
--         -- local up = gs.vertices[v.x-1][v.y+1].up.p_idx == p_idx
--         -- local right = gs.vertices[v.x-1][v.y].right.p_idx == p_idx
--         -- return down and left and up and right 
--     end
--     if quad == "tl" then
--         --   -
--         -- |  |
--         --  - v
--         local left = v.left
--         local up = gs.vertices[v.x-1][v.y].up
--         local right = gs.vertices[v.x-1][v.y-1].right
--         local down = gs.vertices[v.x][v.y-1].down

--         if (down != nil and left != nil and up != nil and right != nil) then
--             return down.p_idx == p_idx and left.p_idx == p_idx and up.p_idx == p_idx and right.p_idx == p_idx 
--         end
--         return false

--         -- local left = v.left.p_idx == p_idx
--         -- local up = gs.vertices[v.x-1][v.y].up.p_idx == p_idx
--         -- local right = gs.vertices[v.x-1][v.y-1].right.p_idx == p_dx
--         -- local down = gs.vertices[v.x][v.y-1].down.p_idx == p_dx
--         -- return down and left and up and right 
--     end
--     if quad == "tr" then
--         --   -
--         -- |  |
--         -- v - 
--         local up = v.up
--         local right = gs.vertices[v.x][v.y-1].right
--         local down = gs.vertices[v.x+1][v.y-1].down
--         local left = gs.vertices[v.x+1][v.y].left

--         if (down != nil and left != nil and up != nil and right != nil) then
--             return down.p_idx == p_idx and left.p_idx == p_idx and up.p_idx == p_idx and right.p_idx == p_idx 
--         end
--         return false

--         -- local up = v.up.p_idx == p_idx
--         -- local right = gs.vertices[v.x][v.y-1].right.p_idx == p_dx
--         -- local down = gs.vertices[v.x+1][v.y-1].down.p_idx == p_dx
--         -- local left = gs.vertices[v.x+1][v.y].left.p_idx == p_idx
--         -- return down and left and up and right
--     end
--     if quad == "br" then
--         --  v-
--         -- |  |
--         --  - 
--         local right = v.right
--         local down = gs.vertices[v.x+1][v.y].down
--         local left = gs.vertices[v.x+1][v.y+1].left
--         local up = gs.vertices[v.x][v.y+1].up

--         if (down != nil and left != nil and up != nil and right != nil) then
--             return down.p_idx == p_idx and left.p_idx == p_idx and up.p_idx == p_idx and right.p_idx == p_idx 
--         end
--         return false

--         -- local right = v.right.p_idx == p_dx
--         -- local down = gs.vertices[v.x+1][v.y].down.p_idx == p_dx
--         -- local left = gs.vertices[v.x+1][v.y+1].left.p_idx == p_idx
--         -- local up = gs.vertices[v.x][v.y+1].up.p_idx == p_idx
--         -- return down and left and up and right
--     end
-- end

function new_line_cursor(gs, line)
    return{
        curr_line = line,
        curr_v = line.v1,
        c = col.red,

        draw = function(s)
            local off = 2
            local x1 = left_edge + (s.curr_line.v1.x -1) * board.box_w
            local y1 = top_edge + (s.curr_line.v1.y -1) * board.box_w
            local x2 = left_edge + (s.curr_line.v2.x -1) * board.box_w
            local y2 = top_edge + (s.curr_line.v2.y -1) * board.box_w
            rectfill(x1 -off, y1 -off, x2 +off, y2 +off, s.c)
            rectfill(x1 -off-1, y1 -off-1, x2 +off-1, y2 +off-1, players[gs.curr_p_idx].col)
            rectfill(x1 -off, y1 -off, x1 +off, y1 +off, s.c)

            -- is this the real vertex? why arent my lines matching up with it? -- fixed
            local v_x = left_edge + ((s.curr_v.x - 1) * board.box_w)
            local v_y = top_edge + ((s.curr_v.y - 1) * board.box_w)
            rectfill(v_x, v_y, v_x + off, v_y + off, col.lgt_grn)

        end,

        update = function(s)
            local v = s.curr_v

            if btnp(❎) then
                if s.curr_line.p_idx != nil then return end 

                s.curr_line.num_placed += 1
                s.curr_line.p_idx = gs.curr_p_idx
                s.curr_line.c = players[gs.curr_p_idx].col

                check_boxes(s.curr_v, gs.curr_p_idx, gs)

                gs.curr_p_idx = get_new_wrap_idx(gs.curr_p_idx, #players, "forwards")

            end

            if btnp(➡️) then
                if s.curr_line.type == "v" then
                    if v.right then s.curr_line = v.right end      -- rotate, if a line exists
                elseif v.x <= gs.cols then
                    s.curr_v = gs.vertices[v.y][v.x + 1]           -- slide
                    s.curr_line = s.curr_v.right or s.curr_v.left  -- last vertex has no right line
                end
            end

            if btnp(⬅️) then
                if s.curr_line.type == "v" then
                    if v.left then s.curr_line = v.left end
                elseif v.x > 1 then
                    s.curr_v = gs.vertices[v.y][v.x - 1]
                    s.curr_line = s.curr_v.right
                end
            end

            if btnp(⬇️) then
                if s.curr_line.type == "h" then
                    if v.down then s.curr_line = v.down end
                elseif v.y <= gs.rows then
                    s.curr_v = gs.vertices[v.y + 1][v.x]
                    s.curr_line = s.curr_v.down or s.curr_v.up     -- bottom row has no down line
                end
            end

            if btnp(⬆️) then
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
    --     update = function(s)
    --         if btnp(➡️) then
    --             debug_p = "->"
    --             -- y stays same, x++
    --             if s.curr_line.type == "v" then
    --                 s.curr_line = s.curr_v.right
    --             else
    --                 local new_x = s.curr_v.x
    --                 if s.curr_v.x != gs.cols then
    --                     new_x = get_new_wrap_idx(s.curr_v.x, gs.cols, "forwards")
    --                 else
    --                     --new_x = get_new_wrap_idx(s.curr_v.x, gs.cols, "forwards")
    --                 end
    --                 local new_v = gs.vertices[s.curr_v.y][new_x]
    --                 s.curr_line = new_v.right
    --                 s.curr_v = new_v
    --             end
    --         end
    --         if btnp(⬅️) then
    --             debug_p = "<-"
    --             if s.curr_line.type == "v" then
    --                 s.curr_line = s.curr_v.left
    --             else
    --                 local new_x = get_new_wrap_idx(s.curr_v.x, gs.cols + 1, "backwards")
    --                 local new_v = gs.vertices[s.curr_v.y][new_x]
    --                 s.curr_line = new_v.right
    --                 s.curr_v = new_v
    --             end
    --         end
    --         if btnp(⬇️) then
    --             debug_p = "v"
    --             -- x staus same, y ++
    --             -- if going from -(h) to |(v), we dont need to incr y, just change to down line
    --             if s.curr_line.type == "h" then
    --                 s.curr_line = s.curr_v.down
    --             else
    --                 local new_y = get_new_wrap_idx(s.curr_v.y, gs.rows , "forwards")
    --                 local new_v = gs.vertices[new_y][s.curr_v.x]
    --                 s.curr_line = new_v.down
    --                 s.curr_v = new_v
    --             end
    --         end
    --         if btnp(⬆️) then
    --             debug_p = "^"
    --             -- x staus same, y ++
    --             -- if going from -(h) to |(v), we dont need to decr y, just change to up line
    --             if s.curr_line.type == "h" then
    --                 s.curr_line = s.curr_v.up
    --             else
    --                 local new_y = get_new_wrap_idx(s.curr_v.y, gs.rows, "backwards")
    --                 local new_v = gs.vertices[new_y][s.curr_v.x]
    --                 s.curr_line = new_v.down
    --                 s.curr_v = new_v
    --             end
    --         end

    --     end

    -- }
--end

function new_game_screen()
    return {
        -- 3rd attempt, lets try with vertices and lines...
        lines = {},
        vertices = {},
        completed_boxes_vs = {},
        --vert_lines_map = {},
        cols = nil,
        rows = nil,



        curr_p_idx = 1,
        --grid = nil,
        cursor = nil,
        init = function(s)
            board = new_board(size)
            s.cols = board.w/board.box_w
            s.rows = board.h/board.box_h
            --s.cursor = new_game_cursor()
            --s.grid = new_grid(board.w/board.box_w, board.h/board.box_h) -- rows, cols, h_ls, v_ls, bs

            s.vertices = get_vertex_array(s.rows, s.cols)
            s.lines = get_board_lines(s.vertices, s.cols, s.rows)

            left_edge = (scr_w - (s.cols*board.box_w)) /2
            top_edge = (scr_h - (s.rows*board.box_w)) /2
            s.cursor = new_line_cursor(s, s.lines[1])
        end,
        draw = function(s)
            local curr_p = players[s.curr_p_idx]

            board:draw()

            --s.grid:draw()
            for l in all(s.lines) do
                l:draw()
            end

            -- player turn
            print_c("player "..curr_p.id.."'s turn!", scr_c, 13, curr_p.col)
            
            -- player scores
            -- board x starts 14 tf 100 size large
            local tab = (100/#players)
            for p in all(players) do
                print("p"..p.id..":"..p.score, 14 + (tab* (p.id - 1)), 117, p.col)
            end

            s.cursor:draw()

        end,
        update = function(s)
            s.cursor:update()
        end
    }
end


-- -- turns "box (x_cell, y_cell), side" into "which edge table, and where in it"
-- function side_to_edge(line_side, x_cell, y_cell)
--     if line_side == "t" then
--         return "h", x_cell, y_cell        -- top of a box is h line row y_cell
--     end
--     if line_side == "b" then
--         return "h", x_cell, y_cell + 1    -- bottom of a box is the row below
--     end
--     if line_side == "l" then
--         return "v", x_cell, y_cell        -- left of a box is v line column x_cell
--     end
--     if line_side == "r" then
--         return "v", x_cell + 1, y_cell    -- right of a box is the next v column
--     end
-- end
-- function is_edge_taken(grid, kind, ex, ey)
--     if kind == "h" then
--         return grid.h_ls[ey][ex]
--     else
--         return grid.v_ls[ey][ex]
--     end
-- end
-- function draw_side(x, y, line_side, c)
--     local bw = board.box_w
--     local bh = board.box_h

--     if line_side == "t" then
--         rectfill(x - 1, y - 1, x + bw + 1, y + 1, c)
--     end
--     if line_side == "b" then
--         rectfill(x - 1, y + bh - 1, x + bw + 1, y + bh + 1, c)
--     end
--     if line_side == "l" then
--         rectfill(x - 1, y - 1, x + 1, y + bh + 1, c)
--     end
--     if line_side == "r" then
--         rectfill(x + bw - 1, y - 1, x + bw + 1, y + bh + 1, c)
--     end
-- end
-- function try_complete_box(g, bx, by, pid)
--     -- off the board? then there is no box here
--     if bx < 1 or bx > g.cols then return false end
--     if by < 1 or by > g.rows then return false end

--     -- already owned? don't score it twice
--     if g.bs[by][bx] then return false end

--     local top    = g.h_ls[by][bx]
--     local bottom = g.h_ls[by + 1][bx]
--     local left   = g.v_ls[by][bx]
--     local right  = g.v_ls[by][bx + 1]

--     if top and bottom and left and right then
--         g.bs[by][bx] = pid
--         return true
--     end
--     return false
-- end
-- function claim(g, kind, x, y, pid)
--     -- pick which table this edge lives in
--     local lines
--     if kind == "h" then
--         lines = g.h_ls
--     else
--         lines = g.v_ls
--     end

--     -- already drawn? refuse
--     if lines[y][x] then return -1 end

--     -- draw it
--     lines[y][x] = pid

--     -- work out the two boxes this edge touches
--     local ax, ay, bx, by
--     if kind == "h" then
--         ax = x    ay = y - 1    -- the box above the line
--         bx = x    by = y        -- the box below the line
--     else
--         ax = x - 1    ay = y    -- the box left of the line
--         bx = x        by = y    -- the box right of the line
--     end

--     -- check both
--     local completed = 0
--     if try_complete_box(g, ax, ay, pid) then completed += 1 end
--     if try_complete_box(g, bx, by, pid) then completed += 1 end

--     return completed
-- end


-- i was struggling with several ideas on how to organise the structure, i succumbed to asking claude and it suggested to keep a grid of LINEs
-- yes this makes sense. I will implement it my own way.

-- function new_grid(cols, rows)
--     local h_lines = {} --    - - -  3   [y][x]  h line row 1
--     local v_lines = {} --   | | | | 4   [y][x]  v line row 1
--     local boxes = {}
-- -- [ 1 = [1, 2, 3],
-- --   2 = [1, 2, 3],
-- -- ] 3 = [1, 2, 3]
--     for y = 1, rows do
--         -- before each row i must set up the row index to put the cols in:
--         h_lines[y] = {} 
--         if y == rows then h_lines[y+1] = {} end
--         v_lines[y] = {}
--         boxes[y] = {}
--         for x = 1, cols do
--             h_lines[y][x] = false -- set each line to no one has drawn it yet
--             v_lines[y][x] = false
--             boxes[y][x] = false

--             -- every row will have an extra vline at the end so
--             if x == cols then v_lines[y][x+1] = false end
--             if y == rows then h_lines[y+1][x] = false end
--         end 
--     end
--     return{
--         rows = rows, 
--         cols = cols, 
--         h_ls = h_lines, 
--         v_ls = v_lines, 
--         bs = boxes,

--         draw = function(s)
--             for i = 1, s.rows do
--                 for j = 1, s.cols do

--                     draw_h_line(s, i, j)
--                     if i == s.rows then draw_h_line(s, i + 1, j) end -- the extra row at the bottom of grid

--                     draw_v_line(s, i, j)
--                     if j == s.cols then draw_v_line(s, i, j + 1) end

--                     -- boxes later
--                 end
--             end
--         end
--         }
-- end

-- function draw_h_line(s, i, j)
--     local player_id = s.h_ls[i][j] 
--     if player_id then
--         local x = board.x + ((j-1) * board.box_w)
--         local y = board.y + ((i-1) * board.box_h)
--         rectfill(x-1, y-1, x+board.box_w+1, y+1, players[player_id].col)
--     end
-- end

-- function draw_v_line(s, i, j)
--     local player_id = s.v_ls[i][j] 
--     if player_id then
--         local x = board.x + ((j-1) * board.box_w)
--         local y = board.y + ((i-1) * board.box_h)
--         rectfill(x-1, y-1, x+1, y+board.box_h+1, players[player_id].col)
--     end
-- end

-- for each side: neighbour offset (dx, dy) and the neighbour's matching side
-- sides = {
--     l = {dx=-1, dy=0,  opp="r"},
--     r = {dx=1,  dy=0,  opp="l"},
--     t = {dx=0,  dy=-1, opp="b"},
--     b = {dx=0,  dy=1,  opp="t"},
-- }

-- function set_edge(x_cell, y_cell, side, c)
--     local cell = get_cell(x_cell, y_cell)
--     if (cell[side]) return false   -- already taken

--     cell[side] = true
--     cell[side.."c"] = c

--     -- mirror onto the neighbour, if there is one
--     local d = sides[side]
--     local nx, ny = x_cell + d.dx, y_cell + d.dy
--     local n = get_cell(nx, ny)
--     if n then
--         n[d.opp] = true
--         n[d.opp.."c"] = c
--     end
--     return true
-- end

-- function get_cell(x_cell, y_cell)
--     local cols = board.w / board.box_w
--     local rows = board.h / board.box_h
--     if x_cell < 1 or x_cell > cols or y_cell < 1 or y_cell > rows then return nil end
--     return screens.game_screen.game_cells[(x_cell-1)*rows + y_cell]
-- end
-- function get_cell(x_cell, y_cell)
--     local rows = board.h / board.box_h
--     return screens.game_screen.game_cells[(x_cell-1)*rows + y_cell]
-- end

-- function get_new_game_cells(size)
--     local b = board
--     local num_cells_w = b.w / b.box_w
--     local num_cells_h = b.h / b.box_w
--     local res = {}
--     for i = 1, num_cells_w do
--         for j = 1, num_cells_h do
--             local x = b.x + ((i * b.box_w) - b.box_w)
--             local y = b.y + ((j * b.box_w) - b.box_w)
--             local v1 = 
--             add(res, new_game_cell(#res+1, x, y))
--         end
--     end
--     return res
-- end


-- function new_game_cell(id, x, y, vs)
--     return {
--         -- --full = false,

--         -- new system: vertices:
--         vs = vs, -- {v1, v2, v...}

--         id = id,
--         l = false,
--         r = false,
--         t = false,
--         b = false,
--         lc = col.blk,
--         rc = col.blk,
--         tc = col.blk,
--         bc = col.blk,
--         b_size = size,
--         x = x,
--         y = y,
--         w = board.box_w,
--         draw = function(s)
--             --rect(s.x+1, s.y+1, s.x + board.box_w-1,  s.y +board.box_w -1, col.red)
--             -- instead of a rectangle, lets color the lines based on lrtb
--             if (s.l) thick_line(3, s.x, s.y, s.lc, "l")
--             if (s.r) thick_line(3, s.x, s.y, s.rc, "r")
--             if (s.t) thick_line(3, s.x, s.y, s.tc, "t")
--             if (s.b) thick_line(3, s.x, s.y, s.bc, "b")
--         end
--     }
-- end

-- -- menu screens etc -- --
function new_player_cust_screen()
    col_w = 25 -- w of a col box
    col_p = 6 -- pad btwn col boxes
    return{
        ---curr_player = players[1],
        curr_player_idx = 1,
        col_opts = {
            new_col_opt(20, 46, col.pnk),
            new_col_opt(20 + col_w + col_p, 46, col.lgt_blu),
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
            if btnp(❎) then
                local curr_col = s.col_opts[s.sel_col_idx]
                if (curr_col.avail == false) return
                players[s.curr_player_idx].col = curr_col.c
                curr_col.avail = false

                local new_idx = s.curr_player_idx + 1
                if new_idx > #players then 
                    screens.game_screen:init()
                    curr_screen = screens.game_screen
                else 
                    s.curr_player_idx = new_idx
                end
            end
            if btnp(⬆️) then
                local new_idx = nil
                for i = 1, 3 do
                    new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "backwards")
                    s.sel_col_idx = new_idx
                end
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)    
            end
            if btnp(⬇️) then
                local new_idx = nil
                for i = 1, 3 do
                    new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "forwards")
                    s.sel_col_idx = new_idx
                end
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)
            end
            if btnp(⬅️) then
                local new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "backwards")
                s.sel_col_idx = new_idx
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)
            end
            if btnp(➡️) then
                local new_idx = get_new_wrap_idx(s.sel_col_idx, #s.col_opts, "forwards")
                s.sel_col_idx = new_idx
                local curr_col = s.col_opts[s.sel_col_idx]
                s.cursor:update(curr_col)
            end  
        end,     
        draw = function(s)
            print_c("player "..players[s.curr_player_idx].id, scr_c, 16, col.wht)
            print_c("select your colour", scr_c, 26, col.pnk)

            rectfill(14, 40, 113, 108, col.wht)
            for c in all(s.col_opts) do
                c:draw()
            end
            s.cursor:draw()
        end
    }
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
            rect(s.x, s.y, s.x+s.w, s.y+s.w, col.blk)
            rect(s.x-1, s.y-1, s.x+s.w+1, s.y+s.w+1, col.blk)
        end,
        update = function(s, curr_col)
            s.x = curr_col.x -1
            s.y = curr_col.y -1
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
            end
        end
    }
end

function new_start_screen()
    return {
        id = "start",
        cursor = new_start_cursor(),
        btns = {new_start_btn(40, "board size", {"small", "medium", "large"}), 
                new_start_btn(80, "players", {"2", "3", "4"})},
        sel_btn_idx = 1,

        update = function(s)
            if btnp(❎) then
                screens.player_cust_screen:init()
                curr_screen = screens.player_cust_screen
            end
            if btnp(⬆️) then
                s.sel_btn_idx = get_new_wrap_idx(s.sel_btn_idx, #s.btns, "backwards")
                s.cursor:update(s.btns[s.sel_btn_idx].y)
            end
            if btnp(⬇️) then
                s.sel_btn_idx = get_new_wrap_idx(s.sel_btn_idx, #s.btns, "forwards")
                s.cursor:update(s.btns[s.sel_btn_idx].y)
            end
            if btnp(⬅️) then
                local curr_btn = s.btns[s.sel_btn_idx]
                local new_idx = get_new_wrap_idx(curr_btn.opts_idx, #curr_btn.opts, "backwards")
                curr_btn.opts_idx = new_idx
                curr_btn:update()
            end
            if btnp(➡️) then
                local curr_btn = s.btns[s.sel_btn_idx]
                local new_idx = get_new_wrap_idx(curr_btn.opts_idx, #curr_btn.opts, "forwards")
                curr_btn.opts_idx = new_idx
                curr_btn:update()
            end   
        end,
        
        draw = function(s)
            local bh = 30
            local bl = 30
            local bw = scr_w - (2*bl)
            local br = bl + bw
            -- cursor
            s.cursor:draw()
            -- logo - to change
            print_c("dots & boxes !! :)", scr_w/2, 10, col.pnk)
            -- buttons
            for b in all(s.btns) do
                b:draw()
            end
            print_c("press X to continue", scr_c, 120, col.pnk)
        end
    }
end

function new_start_cursor()
    return {
        x = 0, --scr_c - 50,
        y = 40 + 2,
        w = scr_w,
        h = 28,
        draw = function(s)
            rectfill(s.x, s.y, s.x + s.w, s.y + s.h, col.lgt_blu)
        end,
        update = function(s, btn_y)
            s.y = btn_y + 2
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
            if s.txt == "board size" then 
                size = s.opts[s.opts_idx]
                debug_p = size
            end
            if s.txt == "players" then 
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

function new_cell()
    return {
        id = id,
        l = false,
        r = false, 
        t = false,
        b = false,
        claimer = nil,
        draw = function(s, drwr)

        end
    }
end

function new_board(size)
    local bw = 10
    local bh = 10
    -- large is default size
    local xf = 14
    local yf = 24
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
            rect(s.x, s.y, s.x+s.w, s.y+s.h, col.drk_blu)
            for i = 0, (s.w/s.box_w) - 1 do
                for j = 0, (s.h/s.box_h) - 1 do 
                    rect(
                        s.x + i * s.box_w, 
                        s.y + j * s.box_h, 
                        s.x + i * s.box_w + s.box_w, 
                        s.y + j * s.box_h + s.box_h,
                        col.drk_blu)
                end
            end
            for i = 0, (s.w/s.box_w) do
                for j = 0, (s.h/s.box_h) do 
                    circ(
                        s.x + i * s.box_w, 
                        s.y + j * s.box_h, 
                        1,
                        col.ylw
                    )
                end
            end
        end
    }
end


-- util ------------------------------------------------------------------------------------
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
00000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
007007000000000000000000000000000000000000000000000ee000000000000000000000000000000000000000000000000000000000000000000000000000
0007700000000000000000000000000000000000000000000ee99e00000000000000000000000000000000000000000000000000000000000000000000000000
00077000000000eeeeeeeeeeeeeeeeeeeeeeeeee0000000ee9999e00000000000000000000000000000000000000000000000000000000000000000000000000
007007000000eeeeeeeeeeeeeeeeeeeeeeeeeeee00000ee999a99e00000000000000000000000000000000000000000000000000000000000000000000000000
000000000000ee999999999999999999999999990000e99aa9999e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9aaaa9a99999999999999aaaaaa000e9a9999999e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9a9999999999999999999999999000e999999999e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000e99999999e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee99999999999999999999999999900000ee999999e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000ee9999e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee999999999999999999999999999000000000ee99e00000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee99999999999999999999999999900000000000ee000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000ee9999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000000ee999999999999999999999999990000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
000000000000eeeeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
00000000000000eeeeeeeeeeeeeeeeeeeeeeeeee0000000000000000000000000000000000000000000000000000000000000000000000000000000000000000
