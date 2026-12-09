-- Hint: the next move of the shortest solution, from any legal position
-- (checked against a breadth-first search over every position up to 6
-- disks), shown and not played; a hint keeps the tower out of the records
-- and from the star.
local DIR = debug.getinfo(1, "S").source:sub(2):match("(.*[/\\])") or "./"
local H = dofile(DIR .. "test_screen_harness.lua")

describe("Hanoi hint", function()
    local Board

    setup(function()
        H.setup(DIR)
        Board = require("board")
    end)
    teardown(function() H.teardown() end)

    -- Positions as strings: char d = the peg of disk d ("1".."3").
    local function key(b)
        local where = {}
        for p = 1, 3 do for _, d in ipairs(b.pegs[p]) do where[d] = p end end
        local t = {}
        for d = 1, b.num_disks do t[d] = tostring(where[d]) end
        return table.concat(t)
    end

    local function boardOf(n, k)
        local b = Board:new{ num_disks = n }
        b.pegs = { {}, {}, {} }
        for d = n, 1, -1 do
            local p = tonumber(k:sub(d, d))
            b.pegs[p][#b.pegs[p] + 1] = d
        end
        return b
    end

    -- Distance of every position to the tower on peg 3 (moves are
    -- reversible, so a search from the goal).
    local function distances(n)
        local goal = string.rep("3", n)
        local dist, queue, head = { [goal] = 0 }, { goal }, 1
        while head <= #queue do
            local k = queue[head]; head = head + 1
            local b = boardOf(n, k)
            for from = 1, 3 do
                local top = b.pegs[from][#b.pegs[from]]
                if top then
                    for to = 1, 3 do
                        local dst = b.pegs[to][#b.pegs[to]]
                        if to ~= from and (not dst or dst > top) then
                            local nk = k:sub(1, top - 1) .. to .. k:sub(top + 1)
                            if not dist[nk] then
                                dist[nk] = dist[k] + 1
                                queue[#queue + 1] = nk
                            end
                        end
                    end
                end
            end
        end
        return dist
    end

    it("is a legal move one step closer, from every position, up to 6 disks", function()
        for n = 1, 6 do
            local dist = distances(n)
            local count = 0
            for k, d in pairs(dist) do
                count = count + 1
                local b = boardOf(n, k)
                assert.are.equal(d, b:movesLeft(), k)
                local from, to = b:nextMove()
                if d == 0 then
                    assert.is_nil(from)
                else
                    b:selectPeg(from)
                    local res = b:selectPeg(to)
                    assert.is_true(res == "moved" or res == "won", k)
                    assert.are.equal(d - 1, dist[key(b)], k)
                end
            end
            assert.are.equal(3 ^ n, count)   -- every position was reached
        end
    end)

    it("from the start, following it builds the tower in 2^n - 1 moves", function()
        for n = 3, 5 do
            local b = Board:new{ num_disks = n }
            for _ = 1, 100 do
                local from, to = b:nextMove()
                if not from then break end
                b:selectPeg(from); b:selectPeg(to)
            end
            assert.is_true(b.won)
            assert.is_true(b:isPerfect())
        end
    end)

    it("is shown, not played, and stays until a move is made", function()
        local s = H.screen("hanoi")
        s:onPegTap(1)          -- a selection, which the hint replaces
        local before = key(s.board)
        s:onHint()
        assert.are.equal(before, key(s.board))
        assert.are.same({ from = 1, to = 3 }, s.board.hint)
        assert.is_nil(s.board.selected_peg)
        assert.are.equal(0, s.board.moves)
        s:onPegTap(1)
        assert.is_not_nil(s.board.hint)  -- picking the disk up keeps it
        s:onPegTap(3)
        assert.is_nil(s.board.hint)
    end)

    it("keeps the tower out of the records and from the star", function()
        local s, _, store = H.screen("hanoi")
        s:onHint()
        assert.is_true(store.puzzle_current.assisted)
        for _ = 1, 10 do
            local from, to = s.board:nextMove()
            if not from then break end
            s:onPegTap(from); s:onPegTap(to)
        end
        assert.is_true(s.board.won)
        assert.is_nil(store.puzzle_records)
        assert.is_nil(store.perfect_3)
        -- the next tower, without help, counts and earns the star
        s:onNewGame()
        for _ = 1, 10 do
            local from, to = s.board:nextMove()
            if not from then break end
            s:onPegTap(from); s:onPegTap(to)
        end
        assert.are.equal(1, store.puzzle_records.solved)
        assert.is_true(store.perfect_3)
    end)

    it("a hint survives a save: the tower reopened is still assisted", function()
        local s, p, store = H.screen("hanoi")
        s:onHint()
        local s2 = H.screen("hanoi", p, store)
        assert.are.equal(1, s2.board:getHintsUsed())
    end)

    it("costs no search: 6 disks, 10 000 hints in well under a second", function()
        local b = Board:new{ num_disks = 6 }
        local t0 = os.clock()
        for _ = 1, 10000 do b:nextMove() end
        assert.is_true(os.clock() - t0 < 1)
    end)
end)
