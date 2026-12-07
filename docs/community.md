# Community server
Python 3.11+, no dependencies. In terminal at repo root:
```powershell
python server/server.py
```
In a second terminal:
```powershell
flutter run -d windows --no-enable-impeller --dart-define=CITYWAY_SOCIAL_URL=http://127.0.0.1:8765
```
Register two distinct accounts to test shared posts and reviews. Server storage is independent of personal SQLite.
For actual deployment, bind behind an HTTPS reverse proxy with persistent disk, request limits, access logs without secrets, and moderation procedures. Pass the HTTPS base URL at build time. Do not expose the development HTTP listener. No server is deployed by this repository. Reports are stored in the reports table for administrator review. One review per account/place; other impressions can be published without a rating. Sessions remain in memory on the client, so a restart requires login. Public photos are optional JPEG/PNG. Feed returns latest 20 posts.
Backend tests: python -m unittest discover -s server -v

Administrator on the server host: `python server/moderate.py reports` and `python server/moderate.py remove-post ID`. Automated checks build a debug APK after passing Flutter and Python tests. Local Windows startup uses two terminals; no cloud service or paid API is required for local demonstration. Public deployment remains a separate task.

## 0.8
Public profiles, one reaction per account/post (idempotent like/unlike), comments, ownership checks, comment reports, paged feed, and editable server URL inside Community. Existing databases are migrated by CREATE TABLE IF NOT EXISTS. Moderator commands: `python server/moderate.py comment-reports`, `python server/moderate.py remove-comment ID`. HTTPS endpoint still needs independent deployment; no credentials or private local diary uploaded. No background push notifications yet.
