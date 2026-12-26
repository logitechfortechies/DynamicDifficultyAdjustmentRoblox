--!nocheck
-- RoadFiles (ServerStorage, server only, Dec 24 2026): the twelve notes on the looping Highway. All twelve = the secret ending is possible.
-- loop = the first loop it can lie there (it stays there in every later one), at = where HighwayStage puts it.
-- {me} = the reader's name, {squad} = everybody on the truck, {count} = how many. Reading one is saved in prof.ext.road.
-- What each round tells: 1 something is wrong. 2 you are not alive the way you were. 3 what this road is. 4 who put you on it. 5 the way to cheat it.
local R = {}
R.CATS = { "The Road", "The Road, Again", "The Road, a Third Time", "The Road, Every Time" }
R.Files = {
	{ id = "RoadManifest", loop = 1, at = "Wreck", where = "In the wreck, where you wake up.", style = "typed", title = "Convoy List", header = "SAKURA DEFENSE FORCE  -  MOVEMENT ORDER 34-B",
		body = [[From: the Sanctuary, Yomikawa
To: Bay Barrier Zero, Tokoyo
Leaves: 3 November, 05:00
Arrives: 3 November, 11:00

Trucks: 5. People:

Sgt. K. Ono
Pvt. S. Hirata
Pvt. M. Kudo
{squad}

(Stamped underneath:)

ARRIVED     no
RETURNED     no
LOOKED FOR     no]] },
	{ id = "RoadTicket", loop = 1, at = "GasStation", where = "At the gas station.", style = "typed", title = "Toll Ticket", header = "TOKOYO EXPRESSWAY  -  TOLL TICKET",
		body = [[IN:     YOMIKAWA     3 Nov     05:14
OUT:     YOMIKAWA     3 Nov     05:14

DISTANCE:     360.0 km
TOLL:     paid

(Written on the back in pen:)

I only ever drove one way.]] },
	{ id = "RoadDelivery", loop = 1, at = "Konbini", where = "At the shop.", style = "hand", title = "Bread Delivery",
		body = [[3 November

The bread came at five like always. Nobody with it. The van was just standing there with the door open and the engine on.

I put the bread on the shelf.

3 November

The bread came at five. I had not sold any of yesterday's, but the shelf was empty, so I put it out again.

3 November

It is still warm.]] },
	{ id = "RoadTaka", loop = 2, at = "Koban", where = "At the police box.", style = "typed", title = "Takahashi's Log", header = "EXPRESSWAY POLICE  -  BOX 3",
		body = [[05:40     Green army truck, going south. {count} inside.
05:40     Green army truck, going south. {count} inside.
05:40     Green army truck, going south. {count} inside.

I thought I had written it twice by mistake. I turned the page back.

It is the same on every page. It is my handwriting. I have been keeping this book for a long time.

I waved this time.

One of you waved back.]] },
	{ id = "RoadYuki", loop = 2, at = "Konbini", where = "At the shop, once Yuki is there.", style = "hand", title = "Yuki's List",
		body = [[Things I know for sure

1. The shutter is down. I pulled it down myself.

2. Somebody knocks at the same time every day.

3. It is always the third of November.

4. When I let them in they do not know my name. I know theirs.

5. {me}. That is one of them.

I am not going to be scared of somebody I have met this many times.]] },
	{ id = "RoadMori", loop = 2, at = "Clinic", where = "At the clinic.", style = "typed", title = "Dr. Mori's Notes", header = "ROADSIDE CLINIC  -  PATIENTS",
		body = [[Soldier, about 30. Walked in, asked for water, said thank you. No pulse. No temperature. Not infected. Polite.

Driver, 52. The same.

Girl from the shop. The same.

I checked the machine. The machine is fine. I checked it on myself.

I am not going to write down what it said.

They are not sick. They came in here to be told that they are not sick, so that is what I tell them.]] },
	{ id = "RoadSurvey", loop = 3, at = "Tunnel", where = "In the camp before the tunnel.", style = "typed", title = "The Stone in Tunnel 7", header = "MINISTRY OF ROADS  -  TUNNEL 7, 1968",
		body = [[A boulder blocks the line at the north mouth. 2.4 metres. There is a rope around it with nine knots.

The men from the village will not touch it. They say it was rolled there to keep the river on its own side.

They do not write the river's name the way we do. On our maps it is 夜見川, the river you see at night. On theirs it is 黄泉川.

I looked it up. It is the river the dead cross.

14 May. We moved the stone.

15 May. The first test car went in at the north mouth at 10:00. It came out at the north mouth at 10:00. I have put this down as a mistake in the paperwork.]] },
	{ id = "RoadKeeper", loop = 3, at = "Shrine", where = "At the shrine.", style = "hand", title = "The Keeper's Story",
		body = [[The way my grandmother told it.

A man went down to the river to bring his wife home. They let him in. They told him two things: do not eat anything, and do not look back.

She had already eaten.

He ran. She ran after him, and so did everybody else who was down there. At the top of the road he rolled a stone across it.

She told him through the stone that she would take a thousand people every day. He told her that fifteen hundred would be born.

They both kept their word. That is all a road is, she used to say. Somebody going down, somebody coming up, and a stone.]] },
	{ id = "RoadPetrov", loop = 3, at = "Union", where = "In the Union's camp.", style = "hand", title = "Petrov's Notebook",
		body = [[First day. We crash.
First day. We crash.
First day. We crash.

I scratch it on the rifle now. The paper forgets and the steel does not.

Every time, one of my men has lost something small. Today Lev could not tell me the name of his dog. Yesterday he could not tell me that he had one.

There is a green truck that comes by. Sometimes they shoot. Sometimes they stop and we share bread. They do not remember either.

I think the ones who remember are the ones who have stopped being angry.]] },
	{ id = "RoadOrder", loop = 4, at = "Tunnel", where = "In the camp before the tunnel.", style = "typed", title = "Order About the Convoy", header = "HIGH COMMAND  -  NOT TO BE COPIED",
		body = [[34-B will not be told.

The water follows whoever is on the road. It always has. While somebody is driving, it stays on the road, and it does not come here.

So somebody has to be driving.

Five trucks are enough. Volunteers would ask questions. Send the ones who have already said that they want to help.

If they come back to the start, that is good. That is what the road is for.

Keep talking to them on the radio. Tell them that they are on schedule.]] },
	{ id = "RoadZero", loop = 4, at = "Union", where = "In the Union's camp.", style = "typed", title = "Directive Zero", header = "СЕВЕРОГРАД  -  SEVEROGRAD, FLEET STAFF",
		body = [[To every unit in the north.

You were sent to get our people out and to hold the harbour. That has not changed.

This has. What the Sakura army let out of the ground does not die, and it does not stop at the sea.

If the black water gets loose on the road to their capital, we will fire. We will not warn you, because there will be no time to. We will not miss, because we are not aiming at anything.

Do not let it out. Do not let anybody else let it out.]] },
	{ id = "RoadLast", loop = 5, at = "Wreck", where = "In the wreck. Not the first time you look.", style = "hand", title = "Your Handwriting",
		body = [[You will not remember writing this. I did not.

The stone had nine knots. Every time the road starts over, it has to use one. Nobody has seen it run out. Everybody drives, or fights, or stops to help, and then the road has a whole day to tie the knots again.

So do not give it a day.

Do not drive. Do not fight. Wake up and start over. Straight away. Nine times.

There is a button for that. It is in the menu. You have known where it is the whole time.

- {me}]] },
}
for _, f in ipairs(R.Files) do f.road = true f.category = R.CATS[math.min(f.loop, #R.CATS)] end
return R
