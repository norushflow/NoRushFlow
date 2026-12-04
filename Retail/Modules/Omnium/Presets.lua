local _, Project = ...
Project.Register("Retail", "NRF", function(...)
local _,B=...
local L = B.L
B.Omnium={TREE=1186}
local O=B.Omnium
O.runes={fire=1279599,orbs=1279596,mend=1279603,shell=1279604,lingering=1287663,crit=1287772,haste=1287774,mastery=1287771,versatility=1287770,overload=1279614,residual=1279615,echoes=1289063,empowerment=1324888,critmass=1325089}
O.labels={fire=L["Entfesseltes Feuer"],orbs=L["Leerenberührte Kugeln"],mend=L["Selbstheilung"],shell=L["Leerenberührter Schild"],lingering=L["Nachwirkung"],crit=L["Kritische Kraft"],haste=L["Tempo"],mastery=L["Meisterschaft"],versatility=L["Vielseitigkeit"],overload=L["Überladung"],residual=L["Restenergie"],echoes=L["Echos"],empowerment=L["Ermächtigung"],critmass=L["Kritische Masse"]}
-- Patch 12.1.7 (live 01./02.12.2026): sechs Reihen, Reihe 4 mit Zusatzknoten.
-- Reihenfolge = Baum: Kern, Verteidigung, Nachwirkung, Wert, Zusatzknoten
-- Ermächtigung (+20 % auf die Werte-Rune), Verstärkung, Reihe 6 Kritische Masse.
-- Method „Best Omnium Folio Runes Builds“, 30.11.2026: Feuer für die meisten,
-- Kugeln für Heiler; Hülle; Überladung. Ermächtigung und Kritische Masse sind
-- Einzelknoten ohne Alternative und werden immer genommen. Werte-Rune je Rolle
-- allgemein (Method: je Spezialisierung simulieren).
O.profiles={
 TANK={"fire","shell","lingering","versatility","empowerment","overload","critmass"},
 HEALER={"orbs","shell","lingering","haste","empowerment","overload","critmass"},
 DAMAGER={"fire","shell","lingering","crit","empowerment","overload","critmass"},
}
-- Baumposition je Profilplatz für die Anzeige.
O.positions={"1","2","3","4","4+","5","6"}
O.roles={"TANK","HEALER","DAMAGER"}
O.roleLabels={TANK="Tank",HEALER=L["Heiler"],DAMAGER=L["Schaden"]}
function O.Preset(spec,class,role)
 local selected=O.db and O.db.role or role
 local src=O.profiles[selected]
 if not src then return nil,L["Rolle noch nicht erkannt"] end
 local out={};for i,v in ipairs(src) do out[i]=v end
 return out,O.roleLabels[selected]..L[" · allgemeiner Standard"]
end
end)
