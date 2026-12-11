# Van Rental Transportation System


## Railway MySQL, Cloudinary, and email

Flutter talks to the Node API; only the API connects to MySQL and Cloudinary.
Do not put a Railway database password, Cloudinary secret, JWT secret, or Gmail
app password in Flutter code, `--dart-define`, or Git.

### Local development

1. Copy `server/.env.example` to `server/.env` and fill in the values below.
   The existing `server/.env` is local-only; keep it untracked.
2. For a local API server, use a local database, or use Railway's public TCP
   proxy only for non-sensitive development data. The public proxy host and
   port are in the MySQL service's Networking settings. A Railway-private
   hostname (usually ending in `.railway.internal`) resolves only from Railway
   services. In this setup, `MYSQL_SSL=true` fails its TLS handshake; a
   read-only connection check succeeds with TLS disabled. For real data, run
   the API inside Railway and use the private MySQL variables described below.
   Configure either `MYSQL_URL` or all five of `MYSQLHOST`, `MYSQLPORT`,
   `MYSQLUSER`, `MYSQLPASSWORD`, and `MYSQLDATABASE`. `MYSQL_URL` takes
   precedence if both forms are present.
3. Generate an API signing key locally with:
   `node -p "require('crypto').randomBytes(48).toString('base64url')"`
   Put the output in `API_JWT_SECRET`. Do not send it in chat.
4. In Cloudinary's dashboard, copy the **Cloud name**, **API Key**, and
   **API Secret** into `CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, and
   `CLOUDINARY_API_SECRET`. Keep the default `CLOUDINARY_FOLDER` or change it
   to your preferred folder. Unit pictures are uploaded by the API and saved
   as secure Cloudinary URLs.
5. For email on Railway Trial, Hobby, or Free plans, use an HTTPS API because
   Railway disables SMTP. To send from Gmail without owning a domain, enable
   the Gmail API in Google Cloud, authorize the sender account for the
   `https://www.googleapis.com/auth/gmail.send` scope, and set
   `GMAIL_ADDRESS`, `GMAIL_OAUTH_CLIENT_ID`, `GMAIL_OAUTH_CLIENT_SECRET`, and
   `GMAIL_OAUTH_REFRESH_TOKEN`. An optional `EMAIL_FROM` must be that Gmail
   account or one of its configured send-as aliases. Alternatively, use
   Resend with `RESEND_API_KEY` and an `EMAIL_FROM` on a verified domain. For
   local development or Railway Pro, Gmail SMTP can use `GMAIL_ADDRESS` and
   `GMAIL_APP_PASSWORD` (a Google **App Password**, not the normal password).
   OAuth refresh tokens expire after seven days while an external OAuth consent
   screen is in Testing. Password reset codes expire after 10 minutes and
   allow up to five attempts.
6. Start the server from the repository root with `npm --prefix server start`.
   It listens on `PORT` (default `3000`). Railway provides `PORT` automatically.
7. Start Flutter with the API URL:


The API URL is the base domain only; the app adds `/api/...` to its requests.
Use the Node API service's public HTTP domain, not the MySQL service's
`*.proxy.rlwy.net` TCP proxy. Check the API at
`https://your-api-domain/health` before building.
Web builds default to the production API's HTTPS domain; override this with
`--dart-define=API_BASE_URL=https://your-api-domain` when building for another
environment. Android builds continue to default to the Android emulator API.

Web sessions and theme preferences are stored by the browser for the current
origin. For local development, keep using `http://localhost:7357`; changing the
host or port, using a private window, or clearing site data starts a separate
browser session. API sign-in tokens expire after 24 hours.

### Railway deployment

Deploy `server/` as a Node service in the same Railway project and environment
as the MySQL service, with `npm start` and `server/` as its root directory. In
that API service's Railway Variables, add `API_JWT_SECRET`, the three
Cloudinary values, and email variables. On Trial/Hobby/Free, either configure
the Gmail API OAuth variables listed above or use Resend with a verified
sender domain. Gmail SMTP variables are supported only on Railway Pro and
above.
For a database using a private or self-signed certificate, set
`MYSQL_SSL=true` and `MYSQL_SSL_CA` to the PEM-encoded CA certificate.
Reference the MySQL service's
private variables for `MYSQLHOST`, `MYSQLPORT`, `MYSQLUSER`, `MYSQLPASSWORD`,
and `MYSQLDATABASE` (Railway's variable editor supports references such as
`${{MySQL.MYSQLHOST}}`; use the actual name of your database service). Set the
Flutter `API_BASE_URL` to the deployed API's HTTPS domain when building the app.
If you configure the five private MySQL variables, remove `MYSQL_URL` from the
API service's Variables; a configured URL takes precedence over those values.
Do not set the API's port to the MySQL port: Railway provides `PORT` for the
HTTP API, while `MYSQLPORT` is only for the API-to-database connection.

The Railway database must already contain the application's tables. Existing
plain-text account passwords are upgraded to PBKDF2 hashes on successful login;
ensure `accounts.account_password` is at least `VARCHAR(100)` (prefer
`VARCHAR(255)`) and `units.unit_picture_ref` can hold Cloudinary URLs (prefer
`VARCHAR(512)` or `TEXT`). The API creates
`account_login_email_notifications` and `account_password_reset_codes` on
demand, so its MySQL user needs permission to create those tables and
insert/update/delete rows. Signup generates numeric `account_code` values that
fit a signed MySQL `MEDIUMINT`.

Before deploying driver rental confirmations, update the existing
`rents_completed` status check to allow the pending confirmation state. First
inspect the current constraint name with `SHOW CREATE TABLE rents_completed;`.
Do not only add a second check: MySQL enforces all checks on the table. Replace
the old status check using its actual name. For example, if it is named
`chk_unit_returned`:

```sql
ALTER TABLE rents_completed
  DROP CHECK chk_unit_returned;

ALTER TABLE rents_completed
  ADD CONSTRAINT chk_unit_returned_check CHECK (
    rent_unit_status IN (
      'Denied',
      'Occupied',
      'Returned',
      'On situation',
      'Waiting Driver Confirmation'
    )
  );
```

If `chk_unit_returned_check` already exists, inspect its definition and drop it
before adding it again; ensure no older status check remains that rejects the
new value.

If approval still returns `ER_CHECK_CONSTRAINT_VIOLATED` after this change,
check the API logs or the error message for the specific constraint name. Also
verify that the schema you inspected is the database configured for the API:
`MYSQL_URL` takes precedence over the separate `MYSQLDATABASE` settings.

Rental approval now reserves the unit and sets the completed-rent status to
`Waiting Driver Confirmation`. The assigned driver must accept or decline;
acceptance changes the status to `Occupied` and queues a requester receipt email
with rental and driver contact details.

New or changed unit images upload to Cloudinary. Older unit rows may still
contain device-local image paths. When an administrator edits one of those
units on a device that still has the old file, the form uploads it and replaces
the path with a Cloudinary URL; otherwise, choose a replacement image. Unit
images must be JPEG, PNG, or WebP and no larger than 5 MB.

The backend sends signup, first-login, role-change, and rental-request emails
through the configured Gmail sender. It authenticates app requests with a
24-hour bearer token; tokens are stored using the platform's secure storage.
Email delivery is started in the background so operations do not wait for SMTP;
delivery failures are logged by the API service.

## App artwork

Image assets live in `lib/assets/`. `background1.jpg` is used for login and
signup, `background2.jpg` for manager/admin and driver accounts, and
`background.jpg` for other signed-in accounts. `icon.png` is the in-app logo.
To regenerate the Android launcher icon after replacing `app_icon.png`, run
`dart run flutter_launcher_icons`.

## Feedback access

All signed-in account roles can submit experience feedback and view the
experience feedback list. Rater email addresses remain visible only to managers
and admins. When the list is empty, the app displays “None available yet.”

## Account passwords

New account passwords and password changes are stored as salted PBKDF2-HMAC-
SHA-256 hashes. Existing plaintext passwords are replaced with a hash the first
time the account successfully signs in. Ensure the MySQL `accounts.account_password`
column can store at least 100 characters (for example, `VARCHAR(255)`).

## Application error codes

Application errors use stable IDs in the form `[VRS-MODULE-NNN]`. Every role
sees a plain-language message and can expand the short diagnostic details.
Common credentials, tokens, and email addresses are redacted. Share the code
and sanitized details when reporting a problem; never share passwords or other
secrets.

Common codes:

- `VRS-AUTH-001` - restoring a saved session
- `VRS-AUTH-002` - verifying account/sign-in data
- `VRS-AUTH-008` - incorrect email or password
- `VRS-SET-002` - loading the saved theme preference
- `VRS-ACCOUNT-001` - changing account details or password
- `VRS-DEST-001` - loading destinations
- `VRS-UNIT-001` - loading units
- `VRS-RENT-001` - loading rental requests
- `VRS-RENT-002` - submitting a rental request
- `VRS-RENT-003` - approving or denying a request
- `VRS-RENT-004` - loading completed or assigned rentals
- `VRS-RENT-005` - updating rental status
- `VRS-NOTIFY-001` - sending an email notification
- `VRS-FEEDBACK-001` - loading feedback

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
