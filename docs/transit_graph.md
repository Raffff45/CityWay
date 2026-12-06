# CityWay transit graph

- Offline, directed stop-occurrence graph. Dijkstra labels include the number of vehicles.
- Boarding, alighting, movement, and walking transfers have separate costs. No reverse edges are invented.
- OSM coordinates and carrier stop order are separate sources; the matcher is approximate and incomplete.
- Regression fixture: public OSM stops on Raiymbek for AET bus 50, no personal location.
- No paid APIs or live arrival predictions. Full city coverage requires an authoritative GTFS or equivalent dataset.
- Diagnostic mode: flutter run -d windows --no-enable-impeller --dart-define=CITYWAY_TRANSIT_DEBUG=true
- AET: https://aet.kz/ru/routes/bus-50/
- OSM attribution: https://www.openstreetmap.org/copyright (ODbL).
