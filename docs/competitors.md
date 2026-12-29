# Speed Rush - competitor research

All prices are the US App Store "In-App Purchases" lists, and ratings are the US store totals, as shown on each app's
public App Store page when this research was done. Nothing here is estimated or invented.

| Game (developer) | Rating (count) | Model | Listed in-app purchases |
|---|---|---|---|
| **Traffic Rider** (Skgames) - https://apps.apple.com/us/app/traffic-rider/id951744068 | 4.6 (49K) | Free + ads + IAP; Game Center leaderboards/achievements; "Data Not Collected" | 20,000 cash $1.99 · Starter Kit $6.99 · Key $1.99 · 60,000 cash $4.99 · Cash Promotion $4.99 · 20 gold $1.99 · Double Cash $4.99 · ZZF 1400 $9.99 · 250,000 cash $19.99 · **Remove Ads $3.99** |
| **Traffic Racer** (Skgames) - https://apps.apple.com/us/app/traffic-racer/id547101139 | 4.3 (8.1K) | Free + ads + IAP; Game Center | 10000 Cash $0.99 · 40,000 Cash $2.99 · 80,000 Cash $4.99 · Starter Kit $5.99 · Cash Doubler $6.99 · Premium Car $9.99 · 300,000 Cash $14.99 · 650,000 Cash $29.99 · 1,500,000 Cash $59.99 · **Remove Ads $1.99** |
| **Racing Fever** (Gameguru) - https://apps.apple.com/us/app/racing-fever/id978359164 | 4.6 (21K) | Free + ads + IAP incl. VIP | Pack of 3 Tickets $2.99 · Pack of 10 Tickets $7.99 · 50.000 Coin $2.99 · 100.000 Coin $4.99 · 250.000 Coin $9.99 · 500.000 Coin $16.99 · 1.500.000 Coin $39.99 · Promo Pack $14.99 · Promo Pack Old $59.99 · Vip Access $12.99 |
| **Need for Speed No Limits** (EA) - https://apps.apple.com/us/app/need-for-speed-no-limits-game/id883393043 | 4.7 (401K), Editors' Choice | Free + IAP; always online; tracking data | Box of Gold $1.99 · Suitcase $4.99 · Sports Bag $9.99 · Gold Stash $19.99 · Special Offer $4.99 · Special Offer Pack $9.99 / $19.99 |

## What players say (quoted from the reviews shown on those pages)
- **Grind / pay walls hurt.** Traffic Rider, "Got to give it to them": career missions get locked behind underpowered bikes,
  endless mode "barely gives you anything", and "this game is extremely Pay to play".
- **Skill should pay.** Traffic Racer, "Wonderful but needs little things": cash should take score and long overtake chains into account.
- **Fair hitboxes.** Traffic Rider, "Overall, good game": at night the traffic hitboxes feel larger than in daytime.
- **Offline and few ads are loved.** Traffic Rider, "Perfect motorcycle game": "very low amount of adds" and "you can play it offline".
  Traffic Racer, "Great game but I have a suggestion": "doesn't need wi-fi".
- **Pushy offers and misleading ads drive deletes.** Racing Fever, "Fake advertisements and begging for money": a VIP pop-up with no
  exit button on first launch, a "$13 A WEEK" VIP, and an ad showing a different game. Deleted within 5 minutes.
- **Timers and event gates frustrate.** NFS No Limits, "VERY FUN BUT HAS SOME FLAWS": event tickets refill too slowly.
- **Slow early pace.** Traffic Racer, "Ok game not my favorite": cars feel slow, and slow traffic blocks the road.

## How Speed Rush responds
- **No stamina, tickets or energy.** Play is unlimited and the whole game works offline.
- **Payouts reward skill, not just time.** Run coins = pickups + distance/50 + 2 per near miss + 5 × best combo.
- **Cars can't be pay-to-win.** Paid and limited cars stay within 0.03 of the best coin car on every stat (a unit test checks this), and the car never changes the score formula.
- **Collision boxes are the same in every environment and lighting.** Night (Neon Night) uses the same hitboxes as day.
- **Gentle ads.** No ads in the first 4 runs. After that: at least 3 runs and 150 s between interstitials, at most 8 a day, and never during a race.
  Rewarded ads are always optional (revive, double coins, extra daily reward). Remove Ads turns off interstitials.
- **No pop-up offers, no subscriptions, no VIP.** The shop opens only when the player taps it.
- **Fast start.** Runs start at about 86 km/h and reach cruising speed of about 180 km/h within the first 6 km, with nitro adding 42%.
  Traffic never blocks every lane.

## Pricing decisions
| Product | Brief | Final | Reason |
|---|---|---|---|
| Remove Ads | $4.99 | **$3.99** | Traffic Rider (the category leader, 49K ratings) sells it at $3.99 and Traffic Racer at $1.99. At $4.99 we would be the most expensive in the set. $3.99 is the leader's price, and our interstitials are already capped. |
| 100 / 550 / 1,200 / 2,500 Rush Gems | $0.99 / $3.99 / $7.99 / $14.99 | unchanged | This matches the competitors' lowest entry points ($0.99 Traffic Racer, $1.99 Traffic Rider/NFS) and stays well below their $19.99 to $59.99 top packs. The bonus grows with pack size (+36%, +48%, +65%). |
| Starter / Sports / Premium Garage / Legendary bundles | $1.99 / $3.99 / $7.99 / $9.99 | unchanged | Competitor "Starter Kit" bundles cost $5.99 to $6.99. A $1.99 starter is a stronger first-purchase hook. All bundles are one-time and restorable. |
| Neon Pulse / Chrome Fire / Aurora Legend style packs | $0.99 / $1.99 / $3.99 | unchanged | These match the cosmetic price points in the brief. They are pure cosmetics with no stats. |

**Cosmetics: gems vs IAP.** Most cosmetics are bought with coins (basic) or Rush Gems (premium 90 to 180 gems, legendary 300 to 400 gems).
That works out to roughly the brief's $0.99 / $1.99 / $3.99 cosmetic values without needing dozens of App Store products.
Three themed packs (above) are real IAPs for players who prefer to buy a look directly.
