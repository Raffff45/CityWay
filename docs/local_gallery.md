# CityWay 0.9 — personal gallery
No community login or web hosting. Add a photo and/or note, select a place and date, view a personal grid or chronological list, search by place/text/date, open or edit a record, copy note text, or delete a record. New entries also mark the selected place visited. Existing local posts stay in the SQLite database and in backups. Images without an actual user photo use a neutral note icon.
Catalog imports named OpenStreetMap objects in 13 non-overlapping bounding-box sectors covering Almaty and adjacent urban areas. Existing IDs stay available. The normal catalog target is at most 10,000 unique IDs including curated places; previously stored records are never discarded to meet the target. Real availability depends on OpenStreetMap coverage and Overpass responses. Categories broadened to shops, cultural heritage, sports, and named civic/services locations. No synthetic records.
Import runs via GitHub Actions and creates a catalog artifact; successful runs attempt a non-forced commit to main. The generated commit may be blocked by repository permissions or a concurrent change. GITHUB_TOKEN pushes do not trigger other workflows automatically; rebuild after pulling the catalog commit. Transport unchanged.

## 0.9.1
The initial bundled catalog import completed just 1/13 Overpass sectors. The GitHub import now uses a Geofabrik Kazakhstan OSM PBF extract, cropped to the Almaty area using osmium-tool. Named nodes and ways are converted to the existing importer format; legacy relation records are retained. The workflow tests the generated catalog and builds an APK with it. The device's manual update uses two documented Overpass endpoints sequentially with backoff and progress. Search results are cached by filter/data revision/GPS; distance and rating sort keys are computed once per place, and the photo gallery is a lazy scrollable grid/list. No guarantee of exactly 10,000 distinct source places until import succeeds. Source: https://download.geofabrik.de/asia/kazakhstan.html and https://www.openstreetmap.org/copyright.

## 0.9.2
Personal gallery supports up to six user photos per entry, individual removal, horizontal previews, fullscreen paging and pinch-to-zoom. Legacy single-photo entries remain readable and backups accept both forms. The latest recorded visit date is retained for places with multiple memories. No public sharing or hosting is required.

## 0.9.3
The map starts with catalog markers hidden. A layer toggle enables larger clusters; the chosen marker, GPS and route remain visible when the catalog layer is off. Search and the place list remain available. Category filters appear when the layer is enabled. Every cold launch displays a skippable animated three-page welcome; first launch adds a local profile/interests page. Existing personal data is not reset. Reduced-motion preference is respected in introductory animations. No server registration or transport changes.

## 0.9.4
Fixes the invalid transition builder which prevented the 0.9.3 build. Home guide hero has a labelled bundled illustration and improved hierarchy. Search has a clear button; favorites shortcut opens profile favorites. Catalog and map selection cards use category icons instead of repeated synthetic thumbnails. The guide has fixed bottom route/start/save controls and confirms clearing the draft. Gallery cards show album size. Personal map opens the actual visited locations, and full history is lazy-loaded. Existing storage and routing are unchanged.

## 0.9.5
Removed public transit from all active CityWay screens, planning settings and routing execution. Only walking and driving remain. Legacy saved bus routes retain their stops and open in walking mode with a notice; previous guide settings normalize to walking. Transit source files remain in the repository for historical reference and existing regression tests, but the application no longer imports the transit screens/service. Road routes still use the public Valhalla service. Route details now display actual selected stops and estimated distance/time rather than an empty transit itinerary.

## 0.9.6
Adds a stable daily discovery card from real curated catalog entries, random unvisited place shortcut, four mood collections, category-colored icons, editable local interests, monthly five-place goal based on last visit dates, and gallery search reset / oldest-newest order. No new server or external service. Personal gallery and walking/driving routes preserved.

## 0.9.7
Adds local named place collections (six visual styles), add/remove places from details or picker, edit names/styles, delete collections, progress per collection, copy place list, convert to a route draft after confirmation. Recent place history is capped at 30 and can be cleared separately. Search matches multiple words in any order and normalizes ё/е. New local fields are included in backups; old backups remain compatible. No additional backend.

## 0.9.8
Adds an in-app monthly walk calendar based on saved routes, day selection, undated route scheduling, rescheduling and calendar export. Adds local spending journal with editable entries, categories, per-month totals, adjustable monthly budget and category breakdown. New records are included in backwards-compatible backups. Matching calendar/wallet shortcut cards appear on home, guide and profile. No new network dependencies.
