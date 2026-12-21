# LARS Frontend

Load Assisted Rotary Stabilising System ground control.

The app opens on Connect. Pick the Bluetooth outgoing COM port and baud, then press Connect. The link is ready only after the operator HEARTBEAT arrives. Mock connect shows the page fold and the ground page without the operator.

## Assets

- `assets/images/fuselage_hero.jpeg` — field background
- `assets/images/fuselage_logo.png` — Fuselage logo

## Run

```powershell
cd C:\Users\AlexA\Downloads\lars_frontend
flutter pub get
flutter run -d windows
```

On a phone, the app stays in landscape.
