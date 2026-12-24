# To-do

## Features
- [ ] **Map view of reminders**: one map showing only your place reminders.
  - [ ] Directions from one reminder to another.
  - [ ] Other useful extras and accessibility options for the map view.
- [ ] **Smart conditions**: per-reminder rules, e.g. weekdays only, only between certain times, conditions on repeats.
- [ ] **Category places**: remind me at *any* grocery, pharmacy, school, bus stop, etc. Needs Google Places API.
- [ ] **Google sign-in + Drive backup**: log in with Google; back up to Google Drive and restore on any device signed in with the same account (like WhatsApp).

## Before publishing
- [x] Switch maps and place search to Google Maps + Places (key in android/local.properties).
- [x] Real AdMob IDs in place; dev phone registered as a test device.
- [x] Package name: com.santo.locationreminder.
- [x] App name: keep "Location Based Reminder".
- [ ] Add the release SHA-1 (from Play's app signing page) to the Maps key.
- [ ] Release signing key (release builds are still signed with the debug key).
- [ ] After publishing: link the app to its Play listing in AdMob; set blocked ad categories.
