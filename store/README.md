# Store submission kit (Google Play / App Store)

Nothing here (or in the game) uses another franchise's names: no "GTA", "Grand Theft Auto", "Ammu-Nation",
"Pay 'n' Spray", "Kill Frenzy", "Wasted" or "Busted". Keep it that way in screenshots and listing text: the
committed screenshots under `screenshots/` predate the renames (they show old signs), so capture fresh ones.

## Listing
- **Title:** Downtown Rampage
- **Short description (≤80):** Top-down city crime action: borrow cars, outrun the cops, take on rival gangs.
- **Full description:**
  > Downtown Rampage is a fast top-down action game set in a sprawling low-poly city. Borrow any car on the
  > street (or break into a parked one), take jobs from three rival gangs on their payphones, and stay ahead of
  > a police force that escalates from patrol cars to roadblocks and armoured vans as your wanted level climbs.
  > Repaint your ride at the spray shop to shake the heat, stock up at the gun shop, and rack up a cash
  > multiplier with missions and mayhem challenges.
  >
  > Play online with up to 8 friends in a shared city: host a room, share the code, and race, team up or fight.
  >
  > Touch controls, gamepad support, and your progress is saved automatically.
  >
  > Contains frequent violence against human characters, including police, with guns, vehicles and explosions,
  > and stylised blood. Not suitable for children.
- **Category:** Game → Action. **Tags:** action, driving, open world, top-down, multiplayer.
- **Contact / website:** https://github.com/SeeingSites/vehicleborrowingsimulator
- **Privacy policy URL:** https://seeingsites.github.io/vehicleborrowingsimulator/privacy.html

## Age rating — answer the questionnaires like this
The rating is assigned by the stores' questionnaires (IARC on Google Play, Apple's on App Store Connect), not by a
file in the build. Answer honestly for the violence; these answers should come out at **PEGI 16 / ESRB Mature 17+ /
USK 16 / Apple 17+**.

**Google Play (IARC) — category "Game":**
| Question | Answer |
|---|---|
| Violence | **Yes.** Realistic-proportioned human characters (low-poly, not cartoon animals/fantasy) are killed. |
| Violence: blood | **Yes**, stylised (red splat decals, no gore/dismemberment). |
| Violence: against police / authority | **Yes.** |
| Violence: weapons | **Yes**: pistol, SMG, shotgun, car explosions; running people over. |
| Violence is rewarded | **Yes**: cash for kills, missions to kill a target. |
| Crime | **Yes**: car theft, mugging, evading police; rewarded with cash. |
| Sexual content / nudity | No |
| Language | No |
| Controlled substances (drugs, alcohol, tobacco) | No |
| Gambling / simulated gambling | No |
| Users can interact / communicate | **Yes**: online multiplayer (players see and fight each other). No text or voice chat. |
| Shares user location | No |
| Digital purchases | No |
| Unrestricted internet access | No |

**Play Console → Target audience and content:** target age **18+** only; the app is **not** designed for children
(keeps it out of the Families programme). Ads: **No**.

**App Store Connect age rating:**
| Item | Answer |
|---|---|
| Realistic Violence | **Frequent/Intense** |
| Cartoon or Fantasy Violence | None |
| Prolonged Graphic or Sadistic Realistic Violence | None |
| Profanity, Sexual content, Nudity, Drugs/Alcohol, Horror/Fear | None |
| Simulated Gambling, Contests | None |
| Unrestricted Web Access | No |
| Made for Kids | No |
Result: **17+**.

## Google Play: Data safety form
- Data collected: **None**. Data shared: **None**.
- Online play sends the player's in-game position, car and health to the relay only while in a room, only to the
  other players in that room; nothing is stored, no accounts, no identifiers, no analytics, no ads.
- Data encrypted in transit: **Yes** (wss). Users can request deletion: not applicable (nothing stored).

## Google Play: build to upload
`DowntownRampage-android-play.aab` from a GitHub Release (attached only when CI signed it with your upload key:
add the `ANDROID_KEYSTORE_B64` / `ANDROID_KEYSTORE_PASSWORD` secrets first, see the main README). In Play Console,
keep **Play App Signing** on: your keystore is the *upload key*, Google holds the app-signing key. Every CI build gets
a higher `versionCode` (the run number), and `versionName` comes from `VERSION`.
