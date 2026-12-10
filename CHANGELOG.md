# Changelog

## 0.9.21
- Smooth scrolling: the game no longer stutters while you scroll through a board. Each turn of the mouse wheel used to count every death in the guild again; now it only moves the list

## 0.9.20
- Killers: a player who killed a guildie gets an Alliance or Horde logo behind their name. New deaths remember it; for older deaths the addon learns it when anyone in the guild sees that player again (target, mouseover or nameplate), and a guildie who killed you has the guild's faction
- Feast of Winter Veil: during the feast every death line in guild chat is a Winter Veil one (156 new lines, also for first deaths, streaks, milestones, rank-ups and the rest). The addon reads the dates from the game's calendar, and falls back to 15 December to 2 January. Beware the Abominable Greench
- Did you know there is a Feedback tab? After logging in, a line in your chat says so (not after a /reload, and no more once you have sent feedback). New: /omen feedback opens the window right on that tab
- Better reports when the game blocks the addon ("Omen Deaths has been blocked from an action"): the addon now notes where it happened, so it can be fixed
- Duel ranking: 7 days without a duel and you sink below everyone who does duel. No more belt swapping between two players who both stopped
- Equal scores: whoever reached a score first stays ahead. Catching up is not passing: you only go above someone by having more. This goes for every board (deaths, killers, victims, repairs, awards and the rank-up lines)

## 0.9.19
- Teamkill: die to the guildie who just beat you in a duel (a damage over time spell still ticking after the duel) and guild chat gets a [TEAMKILL] line of its own

## 0.9.18
- A guildie's death popup no longer comes long after their guild chat line: the messages of your own fresh death now go before any catching up that is waiting to be sent
- The addon keeps how late each popup came, so it can be checked that this is fixed

## 0.9.17
- Lighter catching up: when a guildie logs in after days away, the addon of everyone online now only looks at the messages that can go out right now, instead of the whole waiting list every frame (a week behind is about 1250 deaths: up to 1250 checks per frame before, at most 28 now). Same speed, same messages

## 0.9.16
- Feedback tab: write a bug, an idea, a new death line or anything else to the maker of Omen Deaths (at most 500 letters, 5 a day). Only the maker can read it; it is delivered when you are both online, and you see when it has arrived. A bug report takes your version and the last error along
- The Custom Messages tab (beta, never finished) is gone: new lines can be sent as feedback
- Divine Intervention: a paladin who dies to save someone gets a line of its own in guild chat (with the name of who was saved, when the game tells it) and a gold popup

## 0.9.15
- Hall of Fame: a new character that joins the guild after logging in now gets its place at once, not only at its next level-up
- Hall of Fame: no more cheating in with a made-up level. A level above the one the guild roster shows is ignored, and so is a time in the future
- Duels: every duel between guildies now comes with a joke ("Someone call HR!!!"), also in the guild chat line of a new champion. Running away gets jokes of its own
- Guild chat: a second line when someone takes #1 of the week or the month list (only when really passing someone; the All Time top 3 line goes first)
- Guild chat: a killer whose level the game hides (a skull, shown as ??) gets no level in the line any more, instead of lvl ??

## 0.9.14
- Duels: a belt that goes to #2 after a week without a defense is now always announced in guild chat, also when the new champion is offline or has no addon. Once, by the first guildie with the addon who sees it
- When the game blocks an action of the addon, the addon now remembers which one, so it can be fixed
- 169 new death lines (366 in all, was 197): more for dungeons, the open world, every class and role, falls, lava, streaks and the special lines
- Dungeon lines: a few lines of its own for 24 dungeons, from Blackrock Depths to The Stockade
- The same line never comes twice in a row for the same player
- Weekly awards: three prizes, and the three most remarkable of the week win. Each prize is compared with a normal week: 10 falls when 3 is normal beats a usual Death of the Week. Prizes: Death of the Week, Floor Inspector, Deadliest Foe, Lava Lover, Fish Food, Dungeon Disaster and Grave Tourist (died in the most places)
- No more "blocked" popup from the game in dungeons. It came from a test of raid marks (only on the maker's own character); the test is done, marks by an addon are blocked in Forever

## 0.9.13
- Duels: the champion has to defend the Omen belt within 7 days. No counted duel in a week and the belt goes to #2
- The stone of the champion shows how long is left to defend

## 0.9.12
- The Hall of Fame is now one ranking of the living and the fallen. Who died keeps a place at the level of the first death, with a cross and a grey name. The living keep climbing and can pass them
- From level 30, every level without dying gets a short line in your own chat: "Kestrel reached level 38 deathless (#7 in the Hall of Fame)". Not in guild chat
- Pass a guildie on the Hall of Fame and everyone with the addon sees it: "Kestrel passed Ashveil (#6 in the Hall of Fame)"
- New Duels tab: a duel ranking with one Omen belt. Beat someone above you to take their place, the champion holds the belt until beaten. One duel per pair per day counts. See who is online and whisper a challenge with one click

## 0.9.11
- New Hall of Fame tab: everyone who never died, ranked by level. Level 60 on top, stay alive and level up to climb
- Deathless achievements: reach level 10, 20, 30, 40, 50 or 60 without ever dying and the guild hears it. Each step is bigger, level 60 gets the biggest popup. Battleground deaths do not count
- Your very first death gets its own line, bigger after a longer deathless run
- The death line now shows the level of the killer, as the game shows it: "Hogger (lvl 12)", "(lvl ??)" for a skull
- Smaller tabs, so they all fit next to the window
- Tabs that are not finished yet (Duels, Custom Messages, Raids) are hidden. Type /omen beta to see them
- Behind the scenes, nothing changes in your game: in dungeons and raids the addon checks what raid tools the game allows, to build the Raids tab

## 0.9.10
- New setting Guild repairs (off by default): choose if auto repair may pay from the guild bank. Off means you pay yourself
- The Repairs board now only counts what players paid themselves
- With Guild repairs on, the addon also checks if the guild bank holds enough gold

## 0.9.9
- Dungeons: everyone now posts their own funny line, also in a boss fight. Raids keep one summary per fight

## 0.9.8
- Killers get a face: NPCs in the top 3 show their portrait, and falls, lava, fire, drowning, fatigue and slime each have their own icon. Killers from before this update get theirs as soon as a guildie with this version comes across them
- A brand new window in the game's own style, with icon tabs on the side and the top 3 on real gravestones. Prefer the old one? Type /omen newui
- The Awards tab now shows last week's winners and who is on course this week
- New tabs, still under construction: Duels and Custom Messages
- Fixes: long text no longer runs off a gravestone, and duel results missed while offline now arrive

## 0.9.7
- Behind the scenes, nothing changes in your game: the result of a duel between two guildies is now shared with the guild, to test a future Omen duel ranking

## 0.9.6
- The popup for a guildie's death now shows the same line as guild chat. Both of you need this version; if the killer is not known right away, the popup waits for the line
- Many more lines per class, new lines for class and role together, and role lines in raids and the open world too
- Streaks stand out: [3x STREAK] up front in guild chat, an orange popup, and louder lines at 4, 5 and 10 in a row
- All Time rank-ups: a short [Rank 33 > 32] at the end of your line, and a line of its own when you pass someone in the top 3
- Taking the Spirit Healer's deal now gets you publicly shamed in guild chat
- Fixes a double boss summary: addons now take turns
- A popup can no longer get lost when the message with the line does not arrive

## 0.9.5
- Fixes game stutter when a guildie logs in: the addon no longer re-sends every death it knows each time someone logs in or reloads. Update helps you and your guild most when everyone has it
- Behind the scenes only, nothing changes in your game: the addon keeps a short log of the lines it posts in guild chat (so a flood of lines can be explained), and measures what the game's damage meter and duels give, for future features (boss fights, duels)

## 0.9.4
- Battlegrounds and arenas no longer spam guild chat: those deaths are never posted, and a guildie's death there gives no popup, sound or chat line. They still count on the board under Battlegrounds
- The Guild chat button is now simply On / Off (the "On, battlegrounds too" setting is gone)

## 0.9.3
- Death sound is much louder: it now plays on your Master volume, three times at once
- A popup tells you when a newer version is out (the chat line was easy to miss)

## 0.9.2
- Every place on the board now has its own title, from "Spirit Healer's Favourite" for the most deaths to "Immortal (So Far)" for the fewest (100 titles)

## 0.9.1
- Repairs board: amounts now show with coin icons like the game does ("14s" looked like "148" gold)
- Fixed a measurement on your own PC that counted logging in as coming back from your last death

## 0.9.0
- **New lines for special deaths:** your 10th, 25th, 50th, 100th death and every 100 after that; dying together with a guildie in the same fight; a mob that already killed another guildie today; your first death in more than 3 days; dying right after a level-up; being one-shot from full health
- **Class lines:** every class gets its own jokes ("Kwatta's bubble was on cooldown vs Hogger")
- **Last week's awards** in guild chat after the weekly reset: Death of the week, Floor Inspector (most falls) and Deadliest foe
- **Auto repair:** your gear is repaired when you open a merchant who can repair (on by default, switch it off in the Repairs view or with `/omen repair`), and a new **Repairs** board shows who pays the biggest repair bills
- **Sound button:** hear the human death scream (male or female, like who died) when a guildie dies (off by default)
- Now on CurseForge: install it in the CurseForge app (World of Warcraft → Forever) and it updates itself
- Less work for the addon at every death (old measuring code removed)

## 0.8.9
- Dying the same way again and again gets its own lines ("Hogger 3, Benny 0. Someone call for backup.")
- Dungeon lines fit your role: tanks, healers and damage dealers each get their own
- The update message says when a game restart is needed

## 0.8.8
- The Omen guild logo on the minimap button

## 0.8.7
- New lines for a mob way above your level (red or skull) and for gray mobs
- Leaderboard per raid boss
- A short message in guild chat when a new version is out
- Fixed: a death could give two lines in guild chat

## 0.8.6
- The update message explains how to load the new version

## 0.8.5
- Fixed: a guild chat line could go missing

## 0.8.4
- Old battleground deaths move to the Battlegrounds board
- Only players who are in the guild now are shown

## 0.8.2 and 0.8.3
- Guild chat button with three settings: No BG (default), Off and On
- Fixed: the X did not close the window

## 0.8.0 and 0.8.1
- Health page: which version every guildie runs and whether their addon works
- A message when a guildie runs a newer version, with where to get it

## Before 0.8.0
- Leaderboard for Today, This Week, This Month and All Time, per place
- Killers board, funny lines in guild chat, one summary per boss fight, popup, minimap button
