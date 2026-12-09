-- ---------------------------------------------------------------------------
-- HanoiBoard — Towers of Hanoi game logic
-- ---------------------------------------------------------------------------

local bit = require("bit")

local HanoiBoard = {}
HanoiBoard.__index = HanoiBoard

function HanoiBoard:new(opts)
    opts = opts or {}
    local num_disks = tonumber(opts.num_disks) or 3
    local o = setmetatable({}, self)
    o.num_disks     = num_disks
    o.pegs          = nil
    o.selected_peg  = nil
    o.moves         = 0
    o.won           = false
    o.optimal       = bit.lshift(1, num_disks) - 1
    o:_reset()
    return o
end

function HanoiBoard:_reset()
    local nd = self.num_disks
    self.pegs = {{}, {}, {}}
    for i = nd, 1, -1 do
        self.pegs[1][#self.pegs[1] + 1] = i
    end
    self.selected_peg = nil
    self.moves        = 0
    self.won          = false
    self.hint         = nil
    self.hints_used   = nil
    self.optimal      = bit.lshift(1, nd) - 1
end

function HanoiBoard:newGame(num_disks)
    if num_disks then self.num_disks = num_disks end
    self:_reset()
end

-- Returns top disk of peg p (nil if empty)
function HanoiBoard:_top(p)
    local peg = self.pegs[p]
    return peg[#peg]
end

-- selectPeg: tap action
-- Returns: "selected", "moved", "won", "invalid", "deselected"
function HanoiBoard:selectPeg(p)
    if self.won then return "invalid" end
    if self.selected_peg == nil then
        if #self.pegs[p] == 0 then return "invalid" end
        self.selected_peg = p
        return "selected"
    end
    if self.selected_peg == p then
        self.selected_peg = nil
        return "deselected"
    end
    -- attempt move
    local src = self.selected_peg
    local dst = p
    self.selected_peg = nil
    local top_src = self:_top(src)
    local top_dst = self:_top(dst)
    if top_src == nil then return "invalid" end
    if top_dst ~= nil and top_src > top_dst then return "invalid" end
    -- move (a hint shown is about the position before it)
    self.hint = nil
    table.remove(self.pegs[src])
    self.pegs[dst][#self.pegs[dst] + 1] = top_src
    self.moves = self.moves + 1
    -- check win: all disks on peg 3
    if #self.pegs[3] == self.num_disks then
        self.won = true
        return "won"
    end
    return "moved"
end

-- ---------------------------------------------------------------------------
-- Hint: the next move of the shortest way from any legal position to the
-- whole tower on peg 3.
--
-- Work from the largest disk down, carrying a target peg: a disk already on
-- its target needs nothing, and the next smaller disk keeps the same
-- target. A disk that is not must go from its peg to the target, so every
-- smaller disk has to be on the third peg first: that becomes their target.
-- The smallest disk that has to move, once all the smaller ones sit on its
-- spare peg, moves now. This is the unique shortest solution (each disk
-- that has to move does so exactly once on the way, the rest moving out of
-- its way), and it takes no search: n steps for n disks.
-- Returns from, to (pegs 1-3), or nil when the tower is already built.
-- ---------------------------------------------------------------------------

function HanoiBoard:nextMove()
    local where = {}
    for p = 1, 3 do
        for _, d in ipairs(self.pegs[p]) do where[d] = p end
    end
    local target, from, to = 3, nil, nil
    for d = self.num_disks, 1, -1 do
        local p = where[d]
        if p ~= target then
            from, to = p, target
            target = 6 - p - target
        end
    end
    return from, to
end

-- How many moves the shortest solution from here takes (for the specs and
-- the status): disk d moving costs 2^(d-1), the way nextMove walks them.
function HanoiBoard:movesLeft()
    local where = {}
    for p = 1, 3 do
        for _, d in ipairs(self.pegs[p]) do where[d] = p end
    end
    local target, total = 3, 0
    for d = self.num_disks, 1, -1 do
        if where[d] ~= target then
            total = total + bit.lshift(1, d - 1)
            target = 6 - where[d] - target
        end
    end
    return total
end

-- The hint shown (the move from nextMove), until a move is made or a new
-- game starts. Clears a selection, so the board shows only the hint.
function HanoiBoard:showHint()
    local from, to = self:nextMove()
    if not from then return nil end
    self.selected_peg = nil
    self.hint = { from = from, to = to }
    self.hints_used = (self.hints_used or 0) + 1
    return from, to
end

function HanoiBoard:getHintsUsed()
    return self.hints_used or 0
end

-- A win in the minimum, 2^n - 1 moves (moves can't be undone).
function HanoiBoard:isPerfect()
    return self.won and self.moves == self.optimal
end

function HanoiBoard:serialize()
    local p1, p2, p3 = {}, {}, {}
    for _, v in ipairs(self.pegs[1]) do p1[#p1 + 1] = v end
    for _, v in ipairs(self.pegs[2]) do p2[#p2 + 1] = v end
    for _, v in ipairs(self.pegs[3]) do p3[#p3 + 1] = v end
    return {
        num_disks    = self.num_disks,
        peg1         = p1,
        peg2         = p2,
        peg3         = p3,
        selected_peg = self.selected_peg,
        moves        = self.moves,
        won          = self.won,
        hints_used   = self.hints_used,
    }
end

function HanoiBoard:load(data)
    if type(data) ~= "table" or not data.peg1 then return false end
    self.num_disks    = tonumber(data.num_disks) or 3
    self.pegs         = { {}, {}, {} }
    for _, v in ipairs(data.peg1 or {}) do self.pegs[1][#self.pegs[1] + 1] = v end
    for _, v in ipairs(data.peg2 or {}) do self.pegs[2][#self.pegs[2] + 1] = v end
    for _, v in ipairs(data.peg3 or {}) do self.pegs[3][#self.pegs[3] + 1] = v end
    self.selected_peg = data.selected_peg
    self.moves        = data.moves or 0
    self.won          = data.won   or false
    self.hints_used   = tonumber(data.hints_used)
    self.optimal      = bit.lshift(1, self.num_disks) - 1
    return true
end

return HanoiBoard
