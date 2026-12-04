-- Omniumfoliant 12.1.7: Profile decken den ganzen Baum ab (6 Reihen + Zusatzknoten).
local registered
local Project={Register=function(_,_,fn) registered=fn end}
local chunk=assert(loadfile("Retail/Modules/Omnium/Presets.lua"))
chunk("NoRushFlow",Project)
local B={L=setmetatable({},{__index=function(_,k) return k end})}
registered("NoRushFlow",B)
local O=assert(B.Omnium)
assert(#O.positions==7,"sieben Baumpositionen")
local slots={
 {fire=true,orbs=true},{shell=true,mend=true,lynx=true},{lingering=true},
 {crit=true,haste=true,mastery=true,versatility=true},{empowerment=true},
 {overload=true,residual=true,echoes=true},{critmass=true},
}
local ids={}
for key,id in pairs(O.runes) do
 assert(type(id)=="number" and id>0,key)
 assert(not ids[id],"doppelte Zauber-ID "..id);ids[id]=true
 assert(O.labels[key],"Bezeichnung fehlt: "..key)
end
for _,role in ipairs(O.roles) do
 local p=assert(O.profiles[role],role)
 assert(#p==#O.positions,role..": Anzahl")
 for i,key in ipairs(p) do
  assert(O.runes[key],role..": unbekannte Rune "..key)
  assert(slots[i][key],role..": "..key.." passt nicht auf Position "..O.positions[i])
 end
 local keys,source=O.Preset(nil,nil,role)
 assert(#keys==7 and source:find(O.roleLabels[role],1,true))
end
assert(O.runes.empowerment==1324888 and O.runes.critmass==1325089)
print("test_omnium: ok")
