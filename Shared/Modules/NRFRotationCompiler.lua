local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF = ...
-- Rotation macro compiler. Pure: no UI and no game API. It turns a sequence record into macro
-- text, the data for its secure button and the key bindings of block sequences. Everything that
-- needs the client (spell names, channel and ground spell checks, helpful/harmful) comes in
-- through the optional `game` table; without it the compiler answers from the data alone.
--   game.tr(german, english)   text in the client language
--   game.channeled(name)       true for a channeled spell
--   game.spellName(id)         spell name for a spell ID
--   game.ground(name)          "player", "cursor" or nil for ground-placed spells
--   game.groundCastName(name)  name to cast a ground spell with
--   game.helpful(name), game.harmful(name)
local Compiler = {}
NRF.RotationCompiler = Compiler

Compiler.QUESTION_ICON = 134400
Compiler.TOOLTIP_LINE = "#showtooltip\n"
local questionIcon, tooltipLine = Compiler.QUESTION_ICON, Compiler.TOOLTIP_LINE

-- Raise when the macro text of existing sequences changes: saved sequences with an older
-- record.macroFormat get their macro rewritten once on load.
Compiler.MACRO_FORMAT = 2

-- The only macros the add-on owns: exactly NRFRot<number> and BuddyRot<number>. Nothing else is
-- ever rewritten or deleted, whatever its name resembles or its text contains.
function Compiler.IsAddonMacro(key)
    return type(key) == "string" and (key:match("^NRFRot%d+$") ~= nil or key:match("^BuddyRot%d+$") ~= nil)
end

-- Channeled spells run only while no other line casts: every line of such a sequence gets [nochanneling],
-- so a key press during the channel does nothing instead of cancelling it. Known channels by spell ID cover
-- tooltips that are not loaded yet; the client adapter reads the spell tooltip for the rest.
Compiler.CHANNELED = {[47540] = true, [15407] = true, [5143] = true, [257044] = true, [356995] = true, [113656] = true,
    [64843] = true, [263165] = true, [205021] = true, [391528] = true, [48045] = true, [234153] = true,
    [740] = true, [689] = true, [1120] = true, [755] = true, [10] = true, [5740] = true, [16914] = true,
    [198590] = true, [212084] = true, [404977] = true, [443028] = true, [473728] = true, [51690] = true, [1261193] = true,
    -- Forever ranks: a spell found by name carries the ID of the highest learned rank.
    [17311] = true, [17312] = true, [17313] = true, [17314] = true, [18807] = true, [5144] = true, [5145] = true,
    [8416] = true, [8417] = true, [10211] = true, [10212] = true, [25345] = true, [1240720] = true, [1240721] = true,
    [1316995] = true, [699] = true, [709] = true, [7651] = true, [11699] = true, [11700] = true, [8288] = true,
    [8289] = true, [11675] = true, [3698] = true, [3699] = true, [3700] = true, [11693] = true, [11694] = true,
    [11695] = true, [5138] = true, [6226] = true, [11703] = true, [11704] = true, [6141] = true, [8427] = true,
    [10185] = true, [10186] = true, [10187] = true, [6219] = true, [11677] = true, [11678] = true, [1949] = true,
    [11683] = true, [11684] = true, [17401] = true, [17402] = true, [8918] = true, [9862] = true, [9863] = true,
    [1510] = true, [14294] = true, [14295] = true, [605] = true, [10911] = true, [10912] = true, [12051] = true}

-- Spells placed on the ground (Retail totems such as Surging Totem, area spells, leaps). The sequence
-- button cannot place them (it shows the placement cursor), so they get an own line in the macro:
-- healing and support at the player's feet, damage at the mouse cursor. WoW's helpful/harmful check
-- does not classify ground spells, so the list says where each one goes.
Compiler.GROUND_SPELLS = {
    Retail = {
        -- Metamorphosis (Havoc) transforms in place instead of leaping to the mouse.
        player = {444995, 73920, 98008, 192077, 145205, 34861, 62618, 115315, 191427},
        cursor = {192222, 192058, 61882, 43265, 190356, 2120, 5740, 204596, 32375, 30283, 1122, 152108,
            113724, 6544, 189110, 187650, 1543},
    },
    Forever = {cursor = {10, 2120, 5740, 1510, 16914}},
}

local function identity(_, english) return english end
local function nothing() end
local function same(name) return name end
local function normalize(game)
    game = game or {}
    return {tr = game.tr or identity, channeled = game.channeled or nothing, spellName = game.spellName or nothing,
        ground = game.ground or nothing, groundCastName = game.groundCastName or same,
        helpful = game.helpful or nothing, harmful = game.harmful or nothing}
end

function Compiler.ButtonName(key)
    -- Established character macros still point at the original secure buttons.
    local prefix = key:match("^NRFRot%d+$") and "NRFSequence" or "ForeverBuddySequence"
    return prefix .. key
end
local sequenceButtonName = Compiler.ButtonName

local function mouseoverOptions(g, steps, friendlyOnly)
    local options = {}
    for i, step in ipairs(steps) do
        if step.mouseover == true then
            local help = not step.assistant and ((friendlyOnly and step.helpful) or g.helpful(step.name))
            local harm = not friendlyOnly and (step.assistant or g.harmful(step.name))
            local condition = help and "[@mouseover,help,nodead]" or ""
            if harm then condition = condition .. "[@mouseover,harm,nodead]" end
            if condition ~= "" then options[i] = condition end
        end
    end
    return options
end

-- "[a][b]" becomes "[a,nochanneling][b,nochanneling][nochanneling]" (the empty group keeps the default target).
local function guarded(condition)
    if condition == "" then return "[nochanneling]" end
    return (condition:gsub("%]", ",nochanneling]")) .. "[nochanneling]"
end

local function castSequence(g, steps, options, once, resetTarget, guard)
    local tr = g.tr
    local names, condition = {}
    for i, step in ipairs(steps) do
        if (not not step.oncePerTarget) == once then
            if step.assistant then
                if not resetTarget then return end
                return nil, tr("Einzeltasten-Assistent: Für gemischte Folgen Reset Aus oder Kampf wählen, ohne 1×/Ziel für den Assistenten.",
                    "Single-Button Assistant: For mixed sequences, choose Off or Combat and leave once-per-target off for the assistant.")
            end
            local current = options[i] or ""
            if condition and condition ~= current then
                if not resetTarget then return end
                return nil, once
                    and tr("Bei 1×/Ziel brauchen alle Zauber dieselbe Zielbedingung.",
                        "Once-per-target spells must share the same targeting condition.")
                    or tr("Bei Zielwechsel brauchen alle wiederholten Zauber dieselbe Zielbedingung.",
                        "With Target reset, repeating spells must share the same targeting condition.")
            end
            condition = current
            for _ = 1, once and 1 or (step.repeats or 1) do
                names[#names + 1] = step.castName or step.name
            end
        end
    end
    if #names == 0 or (not resetTarget and condition == "") then return end
    if once then names[#names + 1] = "null" end
    if guard then condition = guarded(condition) .. " "
    elseif condition ~= "" then condition = condition .. "[] " end
    local reset = resetTarget and "reset=target " or ""
    return "/castsequence " .. condition .. reset .. table.concat(names, ", ")
end

-- Macro line for a ground spell, once per target or fight: totems such as Surging Totem can be moved
-- again without a cooldown, and a plain /cast would take every press and stall the sequence.
local function groundLine(g, name, condition, guard)
    local combat = (condition or ""):find("^%[combat") and "combat," or ""
    if guard then combat = combat .. "nochanneling," end
    return "/castsequence [" .. combat .. "@" .. g.ground(name) .. "] reset=target/combat "
        .. g.groundCastName(name) .. ", null"
end

local function groundStep(g, step)
    return not step.macro and not step.assistant and not step.oncePerTarget and g.ground(step.castName or step.name)
end

-- Spell names for priority lines (cooldowns) cast before the sequence step on every press.
local function priorityNames(g, spellIDs)
    local names = {}
    for _, spellID in ipairs(type(spellIDs) == "table" and spellIDs or {}) do
        names[#names + 1] = g.spellName(spellID)
    end
    return names
end

-- A step may be a whole macro block (several /cast lines, tried top to bottom on one press). Such a sequence
-- consists of its button only: every condition lives inside the blocks.
local function hasBlocks(steps)
    for _, step in ipairs(steps) do if step.macro then return true end end
    return false
end

local function launcher(g, record, options)
    local key, steps, mode = record.key, record.steps, record.resetMode
    if hasBlocks(steps) then
        local lines = {}
        if record.attack == "melee" then lines[1] = "/startattack [harm,nodead]" end
        lines[#lines + 1] = "/click " .. sequenceButtonName(key)
        return "/nq\n" .. table.concat(lines, "\n")
    end
    local fallback = g.spellName(record.fallback)
    local priority = priorityNames(g, record.priority)
    -- Raptor Strike queues the next swing. Repeated presses must not
    -- toggle it off. A permanent /startattack would interrupt Auto Shot.
    local queued = record.attack == "ranged" and record.preset == "damage" and not record.presetCustom
        and g.spellName(2973)
    -- A channeled spell anywhere in the sequence, its cooldowns or the fallback guards all lines.
    local guard = g.channeled(fallback)
    for _, name in ipairs(priority) do guard = guard or g.channeled(name) end
    -- Preset hints also work before the client has a tooltip. Never apply them to edited sequences.
    local linked = record.preset and not record.presetCustom
    for _, step in ipairs(steps) do
        guard = guard or (linked and step.channeled)
            or (not step.assistant and not step.macro and g.channeled(step.castName or step.name))
    end
    local nc = guard and "nochanneling" or nil
    local opening, problem = castSequence(g, steps, options, true, true, guard)
    if problem then return nil, problem end
    local lines = {}
    if record.attack == "melee" then
        lines[1] = "/startattack [harm,nodead]"
    elseif record.attack == "ranged" then
        local autoShot = g.spellName(75)
        if autoShot then lines[1] = "/cast [harm,nodead" .. (nc and ",nochanneling" or "") .. "] !" .. autoShot end
    end
    if opening then lines[#lines + 1] = opening end
    -- Cooldowns first: a ready one takes the global cooldown, otherwise the line fails quietly.
    local first, count = #lines + 1, 0
    local priorityCondition = record.combatPriority and "[combat,harm,nodead" .. (nc and ",nochanneling" or "") .. "] "
        or nc and "[nochanneling] " or ""
    for _, name in ipairs(priority) do
        lines[#lines + 1] = g.ground(name) and groundLine(g, name, priorityCondition, guard)
            or "/cast " .. priorityCondition .. (name == queued and "!" or "") .. name
        count = count + 1
    end
    -- Ground steps leave the sequence and get their own line, cast whenever they are ready.
    local rest, restOptions = {}, {}
    local placed = {}
    for _, name in ipairs(priority) do placed[name] = true end
    for i, step in ipairs(steps) do
        if groundStep(g, step) then
            local name = step.castName or step.name
            if not placed[name] then
                placed[name] = true
                lines[#lines + 1] = groundLine(g, name, nil, guard)
                count = count + 1
            end
        else
            rest[#rest + 1] = step
            restOptions[#rest] = options[i]
        end
    end
    steps, options = rest, restOptions
    local cycle
    if #steps == 1 and steps[1].assistant then
        local condition = guard and guarded(options[1] or "") .. " " or options[1] and options[1] .. "[] " or ""
        cycle = "/cast " .. condition .. steps[1].name
    elseif mode == "target" then
        cycle, problem = castSequence(g, steps, options, false, true, guard)
        if problem then return nil, problem end
    elseif mode == "none" then
        -- A shared mouseover condition lets WoW advance only after each successful cast.
        cycle = castSequence(g, steps, options, false, false, guard)
        if cycle and #cycle + (opening and #opening + 1 or 0) > 255 then cycle = nil end
    end
    if cycle then
        lines[#lines + 1] = cycle
    elseif mode ~= "target" then
        for _, step in ipairs(steps) do
            if not step.oncePerTarget then
                if queued and step.name == queued and step == steps[#steps] then
                    -- Before the first shot is learned this is the entire cycle.
                    lines[#lines + 1] = "/cast [harm,nodead] !" .. queued
                else
                    lines[#lines + 1] = "/click " .. (guard and "[nochanneling] " or "") .. sequenceButtonName(key)
                end
                break
            end
        end
    end
    if fallback and #lines > 0 then
        local condition = record.combatPriority and "[harm,nodead" .. (nc and ",nochanneling" or "") .. "] "
            or nc and "[nochanneling] " or ""
        lines[#lines + 1] = g.ground(fallback) and groundLine(g, fallback, condition, guard) or "/cast " .. condition .. fallback
    end
    local body = table.concat(lines,"\n")
    -- Priority lines need the quiet prefix; drop the last ones until the macro fits.
    while count > 0 and #body + 4 > 255 do
        table.remove(lines, first + count - 1)
        count = count - 1
        body = table.concat(lines,"\n")
    end
    -- Leave room for existing sequences that already reach the macro limit.
    local quietBody = "/nq\n"..body
    if #quietBody<=255 then body=quietBody end
    if #body>255 then
        return nil, g.tr("Folge zu lang für ein Makro.", "Sequence exceeds the macro length limit.")
    end
    if count == 0 and (opening or cycle) and #body + #tooltipLine <= 255 then
        body = tooltipLine .. body
    end
    return body
end

-- Data for the secure button of a sequence: one entry per press (repeats expanded), without the
-- once-per-target and ground steps that the macro lines cover.
function Compiler.RunnerPlan(steps, mouseover, game)
    local g = normalize(game)
    local plan = {count = 0, spells = {}, mouseovers = {}, blocks = {}, icons = {}}
    for i, step in ipairs(steps) do
        if not step.oncePerTarget and not groundStep(g, step) then
            for _ = 1, step.repeats or 1 do
                local n = plan.count + 1
                plan.count = n
                plan.spells[n] = step.assistant or step.castName or step.name
                plan.mouseovers[n] = mouseover and mouseover[i]
                plan.blocks[n] = step.macro
                plan.icons[n] = step.icon or questionIcon
            end
        end
    end
    return plan
end

function Compiler.MouseoverOptions(steps, friendlyOnly, game)
    return mouseoverOptions(normalize(game), steps, friendlyOnly)
end

function Compiler.Launcher(record, mouseover, game)
    return launcher(normalize(game), record, mouseover or {})
end

-- options: game (see above), mouseover (conditions per step) and body (an already compiled macro text).
-- Returns {body, mouseover, friendlyOnly, runner} or nil and a problem text. runner is left out for
-- sequences that reset on target change: they run as macro lines only.
function Compiler.Compile(record, options)
    options = options or {}
    local g = normalize(options.game)
    local friendlyOnly = record.preset == "heal" and not record.presetCustom
    local body, mouseover = options.body, options.mouseover or {}
    if not body then
        mouseover = mouseoverOptions(g, record.steps, friendlyOnly)
        local problem
        body, problem = launcher(g, record, mouseover)
        if not body then return nil, problem end
    end
    local plan = {body = body, mouseover = mouseover, friendlyOnly = friendlyOnly}
    if record.resetMode ~= "target" then plan.runner = Compiler.RunnerPlan(record.steps, mouseover, options.game) end
    return plan
end

-- Key bindings of block sequences. `found` lists every action button that holds a block macro:
-- {name = macro key, keys = the keys bound to that button}. Returns the keys to bind to the
-- sequence buttons, a signature that changes with them, and the macros on a bar without any key.
function Compiler.BindingPlan(found)
    local wanted, signature, seen, missing, order = {}, {}, {}, {}, {}
    for _, entry in ipairs(found) do
        local name = entry.name
        if missing[name] == nil then
            missing[name] = true
            order[#order + 1] = name
        end
        for _, key in ipairs(entry.keys) do
            missing[name] = false
            if not seen[key] then
                seen[key] = true
                wanted[#wanted + 1] = {key = key, button = sequenceButtonName(name)}
                signature[#signature + 1] = key .. "=" .. name
            end
        end
    end
    table.sort(signature)
    local unbound = {}
    for _, name in ipairs(order) do
        if missing[name] then unbound[#unbound + 1] = name end
    end
    return {wanted = wanted, signature = table.concat(signature, ";"), unbound = unbound}
end
end)
