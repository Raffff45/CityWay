# CityWay 0.5 — local personal guide

- Four user-initiated geographic OSM requests; merge by stable IDs. Existing places remain. Download count depends on the source.
- Projected grid clusters retain all filtered places; tap to zoom or choose a member at high zoom.
- Date selection and saved-route metadata; cost and duration are estimates, not verified prices or opening hours.
- Diary: searchable place selector, edit/remove photos and text, confirm removal.
- Profile: newly recorded visits have a date; older visits without timestamps remain unknown.
- SQLite writes skip unchanged collections after successful transactions; optional bundling: `dart run tool/preload_catalog.dart` (merges rather than deletes existing records).
- Local SQLite; no shared accounts, remote social network or moderation backend.
- Transit graph unchanged. Android build/device testing remains outstanding.
- flutter analyze --no-fatal-infos; flutter test; flutter run -d windows --no-enable-impeller
- OSM: https://www.openstreetmap.org/copyright
