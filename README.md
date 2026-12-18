# Breakline

**DEV BY MIZAN**

<sub>Special thanks to my supporters for playing my games: Apple, Ankan, Aman, Raihan, Tanbir, Fahim, Imtiaz, Imran, Annu and Bishal.</sub>

Open **fps-prototype/project.godot** in **Godot 4.7 stable** (GL Compatibility) and press Play. The game starts in **Play with Bots**. Both **Port 08** and **Foundry 01** run locally with no network. **Custom** connects only when you create or join a room.

## Winter Evo skins

Open **Weapons** in the lobby, select a gun, then choose **Lv. 1–7**. Drag the model to rotate it, tap **Preview** to replay the selected effect, then **Equip** to save that level for the gun. **Remove** restores its standard finish. All levels are available immediately.

Check **Show in Lobby** to have the center operator hold that gun and level. Uncheck it to holster the gun. This choice is saved separately from the finish you equip in matches.

Every equipped Evo skin has a glowing reload animation, ice trails and its own elimination effect. Eliminating the last standing opponent triggers **Final Shot** in every team size, including 1v1. A knock alone does not count.

Preview **Lv. 5** for the animated kill feed, **Lv. 6** for the elimination medal and **Lv. 7** for the **Quatra** final takedown. Each gun has a different animation: AK-47 lightning, UMP soundwaves, AWM eclipse, M590 eruption, M1887 firebird, MAG-7 lotus and pistol prism. Skins are cosmetic in both Play with Bots and Custom. In Custom, other players see your finish, trails and elimination effects. Players still buy their loadouts normally.

To move the level-7 announcement, go to **Settings → Controls → Edit HUD**. Drag **Quatra**, adjust **Size**, then choose **Apply**. The crown and Final Shot label move together. **Reset** restores the default HUD layout after you apply it.

## Deploy the game server with a phone

Use a mobile browser. Turn on **Desktop site** if the dashboard hides a setting.

1. Sign in to [GitHub](https://github.com), create a **private** repo with an initial README, then **Add file → Upload files**. Select the downloaded **Breakline-GitHub.zip** itself, with that exact filename. Commit to the branch you plan to deploy. No need to unpack hundreds of files on the phone.
2. At [Render](https://dashboard.render.com/), use the **existing Web Service** for the hostname configured in [net.gd](fps-prototype/autoload/net.gd) if you control it and intend to replace that deployment. Otherwise use **New → Web Service**. Connect the repo and branch. Select the **Node** native runtime (not a Static Site). Use one instance. Choose the free instance if available and appropriate. Do not create a second service expecting it to inherit an existing hostname.
3. For the **single ZIP upload**, leave **Root Directory** blank. Enter:
   - **Build Command:** `unzip -oq Breakline-GitHub.zip && bash fps-prototype/server/build.sh`
   - **Start Command:** `bash fps-prototype/server/start.sh`
   - **Health Check Path:** `/healthz`
   - Leave **PORT** to Render. No database, API key, or extra service is needed.
4. Save and deploy. When the service is Live, visit its **HTTPS** address with **/healthz** appended. Expect **OK**. The game connects via secure WebSocket at **/breakline** with subprotocol **breakline-3**. Use matching builds on both phones; opening the socket URL as a regular page is not a test.
5. If Render assigned a different hostname, unpack the project on the phone, change **SERVER_URL** in **fps-prototype/autoload/net.gd** to the new **wss://** base address (no path), and re-export the game for both players. The server does not need that URL to listen. Open the health page before playing if a [free service has gone idle](https://render.com/docs/free); a cold start may take about a minute.

**For a normal source checkout instead:** extract this ZIP into the repository root, commit the contents including the hidden ignore file, and set Render **Root Directory** to `fps-prototype`, **Build Command** to `bash server/build.sh`, **Start Command** to `bash server/start.sh`. Do not combine the two deployment methods. See [Render Web Services](https://render.com/docs/web-services).

## Play together

- Host: choose **Custom**, a map, then **Play**. Enter a callsign and pick a team size. Open **Practice Mods** to set separate Blue and Red sizes, bot fill, round rules, credits, kit, map and combat options. Tap **Apply** to keep the settings for this room. Tap **Create Room** and share the six-character room code privately.
- Friend: **Custom → Play**, enter a callsign and the code, then **Join Room**. Use **View Mods** to check the host’s settings. Choose sides, then everyone taps **Ready Up**. The host taps **Start Match**. The host can also change **Practice Mods** in the room before starting. Changing mods or switching teams clears readiness for everyone.
- Buy gear each round. Ready skips the remaining buy countdown when all humans agree. First to four wins by default. A brief connection drop keeps a seat for 30 seconds and automatically retries while the game is running. Explicit leave releases it immediately. The online match keeps running while a player pauses.
- Rooms and scores are in memory on one instance. A service restart or deploy ends rooms. Room codes are for friends, not account authentication.

[Controls, Android export, local server and tests](fps-prototype/README.md) · [Asset notes](CREDITS.md)
