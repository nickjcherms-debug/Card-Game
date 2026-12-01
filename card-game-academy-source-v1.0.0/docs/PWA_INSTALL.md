# Web app (PWA) — for iPhone, iPad and any browser

The web version is the free way to use Card Game Academy on Apple devices without a Mac.
It must be **hosted over HTTPS** — opening an HTML file from Google Drive or a ZIP will not work,
because browsers only run the app's offline service worker on a proper website.
This project publishes it to **GitHub Pages** for free (see `GITHUB_SETUP.md`):

`https://<your-github-username>.github.io/card-game-academy/`

## iPhone / iPad (Safari)
1. Open the link above in **Safari**.
2. Wait until the home screen of the app appears (first load downloads everything).
3. Tap **Share** (square with an arrow) → **Add to Home Screen** → **Add**.
4. Launch it from the new icon. After one online visit, lessons and games work offline.

## Android (Chrome)
Open the link → menu ⋮ → **Install app** / **Add to Home screen**.

## Differences from the native app
- Progress is stored in the browser for that site. Clearing Safari website data erases it — use
  *Settings → Back up progress* now and then.
- iOS may remove storage for web apps that have not been used for several weeks.
- Vibration/click sounds are not available in Safari.
- Performance on older devices is lower than the native Android app.
