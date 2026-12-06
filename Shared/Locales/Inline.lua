local _, Project = ...
-- Texts written directly in the code are German with an English fallback: tr("deutsch", "english").
-- Other locales add their translation, keyed by the German text, in Inline_<locale>.lua. A missing
-- entry falls back to the English text.
Project.InlineL = Project.InlineL or {}
function Project.Inline(german, english)
    return Project.InlineL[german] or english
end
