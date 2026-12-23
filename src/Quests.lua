local _, A = ...

-- Retail 12.1.7.71586, Midnight S2. Track observed offers and hand-ins without predicting rotations.
-- A key describes one objective. More than one ID under a key denotes alternatives.
-- Otherworldly Sparks (96725/96726) were retired at the start of Season 2.
A.QuestGiver, A.WeeklyLevel = 254971, 90
A.Weeklies = {
    {key="sparks", name="Sparks of War", short="Sparks of War", icon=132847, board=true,
        ids={93423,93424,93425,93426,96808},
        variants={"Eversong Woods","Zul'Aman","Harandar","Voidstorm","The Coiled Isle"},
        hint="Collect 100 Sparks of War with War Mode on."},
    {key="unrated", name="Enshrouded (unrated)", short="Enshrouded: Unrated", board=true,
        ids={93506,93505,93504}, legacy={"battle","war","skirmish"},
        variants={"Enshrouded in Battle","Enshrouded in War","Enshrouded in Skirmishes"},
        labels={"BG","Epic","Skirmish"},
        hint="Random Battlegrounds, Epic Battlegrounds or Arena Skirmishes."},
    {key="rated", name="Enshrouded (rated)", short="Enshrouded: Rated", board=true,
        ids={93499,93502,93503}, legacy={"arena","shuffle","team"},
        variants={"Enshrouded in Arenas","Enshrouded Solo","Enshrouded in Teamwork"},
        labels={"Arena","Shuffle","Teamwork"},
        hint="Party-rated arenas, Solo Shuffle or rated battlegrounds / Blitz."},
    {key="brawlQuest", name="Something Different", short="Brawl", icon=132337,
        ids={47148}, hint="Win a PvP Brawl. Check the offer on entering a Brawl."},
    {key="event", name="PvP bonus event", short="Bonus Event", icon=133469, optional=true,
        signs={186403,186401}, labels={"BG","Skirmish"},
        ids={93593,93600}, variants={"A Call to Battle","The Arena Calls"},
        hint="Check the current weekly bonus event in Silvermoon."},
}
