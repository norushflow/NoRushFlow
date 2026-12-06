local _, Project = ...
Project.Register("Both", "NRF", function(...)
local _, NRF = ...

-- Brand values of the rotation module. BuddyRotation gets the same sources with only this table
-- replaced (BuddyRotation/tools/sync.py). Macro keys and button names already in players'
-- macros (NRFRot, BuddyRot, NRFSequence, ForeverBuddySequence) are matched in the compiler and
-- stay as they are; keyPrefix is only used for new keys.
-- BRAND BEGIN
NRF.RotationBrand = {
    name = "NRFRotation",                 -- prefix of chat messages
    title = "NoRushFlow · Rotation",      -- window title
    keyPrefix = "NRFRot",                 -- new macro keys: keyPrefix .. number
    deleteDialog = "NRF_DELETE_ROTATION", -- StaticPopup name
    slash = "NRFROTATION",                -- SlashCmdList key; the quiet command appends QUIET
    aliases = { "/nrfrotation", "/buddyrotation" },
}
-- BRAND END
end)
