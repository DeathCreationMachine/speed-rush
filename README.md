# Speed Rush

Premium endless 3D highway racer for iPhone (SceneKit gameplay, SwiftUI menus, portrait).

- `Sources/SpeedRushCore` - platform-independent game rules: run simulation (lanes, traffic, near misses, nitro, shield, revive),
  catalog (13 cars in 5 tiers, cosmetics), economy, missions, daily rewards, achievements, ad policy, purchases. Unit tested on Linux (`swift test`).
- `App/` - iOS app: SceneKit renderer, SwiftUI screens, StoreKit 2 + RevenueCat, AdMob + UMP + ATT, Game Center, PostHog, audio, haptics, Arabic RTL.
- `UITests/` - screenshot tests used for visual QA.
- CI: `core-tests.yml` (Linux), `visual-qa.yml` (simulator screenshots), `testflight.yml` (archive + upload; never submits for review).

See CREDITS.md for asset licenses. © SQUiDSAiF
