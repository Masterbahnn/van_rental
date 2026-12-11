# Van Rental Transportation System

A Flutter web/mobile client backed by a Node.js/Express API and MySQL. The API
handles authentication, rental workflows, account permissions, email delivery,
and unit-image uploads. Roles are `client`, `driver`, `manager`, and `admin`.

A van transport rental system is a web-based system with dedicated application for mobile designed to streamline the process of renting rented vans. It provides a centralized platform where customers can browse available units, check rental rates, make reservations, and manage bookings with ease. The best use case in this system is for rental business, tourist companies, and transport groups that bring passengers and handle destinations. The features include posted unit rents with descriptions and rates, manages occupied, available and unavailable units, process transactions and handle proper documents to authorize transactions to avoid legal issues arises.

The problem of the current system that it used paper-based system, which requires documents and supporting credentials to be submitted physically. Also, the system is not centralized and used different platforms and approaches to do the rental business which the client cannot found out if the unit was still available on the date they wanted to book or rent. Take note that some rental business requires you to go to their location to rent the dedicated vans for passenger needs, and you cannot know if the business is legitimate or not.
The solution to the problem is using the centralized system where we can handle the van rentals and have statistics and legal requirements to identify legitimate renters. Also, all transactions and receipts are held to the system as well that it can store bookings, transactions, and reservations. As well as used to contact between the client and renters, know when the said unit is available and can arrange transactions and documents inside the system.

## Features and screens

| Feature | Screen(s) | What it does |
| --- | --- | --- |
| Authentication | `lib/login.dart`, `lib/signin.dart`, `lib/forgot_password.dart` | Sign in, create an account, and reset a password using an emailed code. |
| Browse and request a rental | `lib/screens/home.dart`, `lib/screens/units.dart`, `lib/screens/unit_info/` | Browse units and destinations, select a driver, and submit a rental request. |
| View customer requests | `lib/screens/rent_requests.dart`, `lib/screens/rent_request.dart` | Review request and rental details and their current status. |
| Driver tools | `lib/screens/driver_mgmt/` | Track assigned rentals, update rental status, and respond to confirmation requests. |
| Management dashboard | `lib/screens/manager.dart`, `lib/screens/management/` | Manage units, requests, completed rentals, feedback, destinations, and accounts. |
| Drivers and feedback | `lib/screens/drivers.dart`, `lib/screens/feedback_experience.dart`, `lib/screens/management/feedback.dart` | Browse drivers and ratings; submit and manage experience feedback. |
| Account and app settings | `lib/screens/settings.dart`, `lib/screens/settings/` | Edit account details, change password, toggle theme, open role-specific tools, and sign out. |

After signing in, everyone gets Home, Units, My Requests, and Settings. Managers
and admins open the management dashboard from Settings; drivers open Driver
Management there. New sign-ups are created with the `client` role.

## Repository structure

```text
lib/
  database/       API client and Dart models for accounts, units, rentals, etc.
  screens/        Customer, driver, and management screens
    driver_mgmt/  Driver tracking and rental confirmations
    management/   Manager/admin tools
    settings/     Account, password, and about screens
    unit_info/    Unit details and rental request form
  services/       Session/theme storage, notifications, image storage, errors
  utils/          Date and rental-status helpers
  assets/         App icon and backgrounds
  main.dart       Theme setup and app entry point
  auth_gate.dart  Restores a saved session or opens Login
  navigator.dart  Signed-in customer navigation
server/
  server.js       Express routes, authorization, MySQL and Cloudinary access
  email_delivery.js
  account-code.js
  *.test.js       Node.js API helper tests
test/             Flutter widget, model, and service tests
android/          Android project files
web/              Flutter web entry point and assets
pubspec.yaml      Flutter dependencies and Dart SDK constraint
```

## Requirements

- Flutter with Dart **3.13.2 or newer** (see `pubspec.yaml`).
- Node.js **18 or newer** and npm.
- MySQL 8 recommended.
- Cloudinary account for unit-picture uploads.
- An email provider for password resets and email notifications.

## Local setup

### 1. Install dependencies

Run these commands from the repository root:

```bash
flutter pub get
npm ci --prefix server
```

### 2. Configure and start the API

Copy `server/.env.example` to `server/.env`, then set the required values.
`server/.env` is local-only; never commit secrets.

The API requires:

- `API_JWT_SECRET`: a randomly generated secret of at least 32 characters.
- Either `MYSQL_URL` (or `DATABASE_URL`) **or** all of `MYSQLHOST`,
  `MYSQLPORT`, `MYSQLUSER`, `MYSQLPASSWORD`, and `MYSQLDATABASE`.
- Cloudinary credentials if management users will upload unit pictures.
- Email-provider credentials if email features will be used.

`MYSQL_URL` takes precedence over `DATABASE_URL` and the individual MySQL
variables. For local MySQL or a development TCP proxy that does not support
TLS, set `MYSQL_SSL=false`; use TLS and `MYSQL_SSL_CA` when required by the
database provider.

Generate a signing secret locally:

```bash
node -p "require('crypto').randomBytes(48).toString('base64url')"
```

Start the API in its own terminal:

```bash
npm --prefix server start
```

It listens on `PORT` (default `3000`). Check API and database connectivity at
`http://localhost:3000/health` and `http://localhost:3000/health/database`.

### 3. Start the Flutter app

For Flutter Web using a local API:

```bash
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000
```

Android emulator builds default to `http://10.0.2.2:3000`. For a physical
device, set `API_BASE_URL` to the development computer's LAN address and ensure
the device can reach it. Web builds default to the production API unless
overridden with `--dart-define`.

Run checks from the repository root:

```bash
flutter analyze
flutter test
npm --prefix server test
```

## Email provider setup

Choose a provider supported by the deployment environment:

### Gmail API over HTTPS

Use this to send from a Gmail account on Railway Trial, Hobby, or Free plans
without owning a domain. Railway blocks SMTP on those plans.

1. In Google Cloud, create a project and enable the Gmail API. Configure the
   OAuth consent screen and add the sender Gmail account as a test user if the
   app is in Testing.
2. Create a **Web application** OAuth client and add
   `https://developers.google.com/oauthplayground` as an authorized redirect
   URI.
3. Open [Google OAuth Playground](https://developers.google.com/oauthplayground/).
   In its settings, enable **Use your own OAuth credentials** and enter the
   client ID and secret. Request the scope
   `https://www.googleapis.com/auth/gmail.send`, authorize using the sender
   Gmail account, and exchange the authorization code for tokens. Store the
   returned refresh token securely.
4. Configure these API environment variables:
   `GMAIL_ADDRESS`, `GMAIL_OAUTH_CLIENT_ID`, `GMAIL_OAUTH_CLIENT_SECRET`, and
   `GMAIL_OAUTH_REFRESH_TOKEN`.
5. `EMAIL_FROM` is optional. If set, it must be the authorized Gmail address or
   an alias configured in that Gmail account's "Send mail as" settings.

The server refreshes access tokens as needed. Google refresh tokens expire
after seven days if an external OAuth consent screen remains in Testing. Keep
OAuth credentials and refresh tokens in secret storage, never in the Flutter
app or source control. Configure all Gmail OAuth variables together: setting
any of them selects Gmail API delivery and a partial configuration will fail
instead of falling back to another provider.

### Resend HTTPS API

Resend works on Railway Trial/Hobby/Free, but requires a domain you own and
verify. Set `RESEND_API_KEY` and `EMAIL_FROM`, for example
`Van Rental <no-reply@mail.yourdomain.com>`. Add the DNS records Resend supplies
at the provider managing your domain, then wait for Resend to verify it.

### Gmail SMTP

For local development or Railway Pro and above, set `GMAIL_ADDRESS` and
`GMAIL_APP_PASSWORD` (a Google App Password, not your normal Gmail password).
Railway Trial/Hobby/Free plans block SMTP connections.

## Online deployment

### Railway API and MySQL

1. Create or select a Railway project and environment. Provision a MySQL
   service, and create the API service from this repository with `server/` as
   its root directory and `npm start` as its start command.
2. Add the API variables in the API service's Railway Variables. Set
   `API_JWT_SECRET`, Cloudinary values if needed, and the email variables for
   the provider you chose.
3. Connect the API to MySQL with either `MYSQL_URL`/`DATABASE_URL` or Railway
   private variable references for all five `MYSQL*` values. Prefer private
   networking; a Railway-private hostname is not reachable from a local
   computer. If using a private/self-signed CA, configure `MYSQL_SSL=true` and
   `MYSQL_SSL_CA` as required.
4. Deploy and verify `https://<api-domain>/health` and
   `https://<api-domain>/health/database`.

Railway applies variable edits as staged changes; review and deploy them. Do
not set the API's `PORT` to the MySQL port. Railway provides the HTTP `PORT`;
`MYSQLPORT` is only for the database connection.

### Flutter Web and Android

Build Flutter Web with the deployed API URL embedded in the app:

```bash
flutter build web --release --dart-define=API_BASE_URL=https://<api-domain>
```

Deploy the generated `build/web` directory to Vercel or another static host.
The repository does not include a Vercel-specific build configuration, so the
host must be configured to install Flutter, run the build command above, and
serve `build/web`.

Build a release APK with the same API URL:

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://<api-domain>
```

`API_BASE_URL` is a compile-time setting; rebuild the client when changing the
API domain. Browser sessions and theme preferences are scoped to the current
web origin.

## Database information

**The repository does not contain a complete SQL schema or migration for the
core tables.** Provision/import the application's base schema before starting
the API. The API creates only its two auxiliary account tables automatically.

| Table | Purpose and key relationships |
| --- | --- |
| `accounts` | Login, profile, role (`client`, `driver`, `manager`, `admin`) and password hash. |
| `units` | Vehicle details, status, passenger limit, rate, and picture URL. |
| `destinations` | Origin, destination, route code, and distance. |
| `rents_requests` | Customer, unit, destination, assigned driver, passengers, days, and agreed rate. |
| `rents_completed` | Rental decision/status, payment amounts, discount, change, and notes; references a request. |
| `rating_drivers` | Rater, driver, 1-5 rating, and optional description. |
| `rating_experience` | Rater, 1-5 rating, experience category, and optional description. |
| `account_login_email_notifications` | Created on demand to track first-login notification emails. |
| `account_password_reset_codes` | Created on demand; stores hashed, expiring reset codes and attempt counts. |

Rental requests link an account, unit, destination, and assigned driver;
completed rentals reference their request. Driver ratings link both the rater
and driver accounts, and experience feedback links its rater account. Sign-up
creates `client` accounts only; assign elevated roles through a controlled
administrative process.

Important schema requirements:

- `accounts.account_password` should be `VARCHAR(255)` (at least 100 characters).
  Existing plaintext passwords are upgraded to PBKDF2 hashes on successful
  login.
- `accounts.account_code` must fit a signed MySQL `MEDIUMINT`.
- `units.unit_picture_ref` should be `VARCHAR(512)` or `TEXT` for image URLs.
- The `rents_completed.rent_unit_status` constraint must allow `Denied`,
  `Occupied`, `Returned`, `On situation`, and `Waiting Driver Confirmation`.
- The API's MySQL user needs permission to create/insert/update/delete the two
  auxiliary tables listed above.

## Application error codes

Errors are shown as `[VRS-MODULE-NNN]` with a plain-language message. When
available, expand **Show details** for sanitized diagnostics. Share the code
and sanitized details when reporting a problem; never share passwords, tokens,
API keys, or database credentials.

| Code | Meaning |
| --- | --- |
| `VRS-AUTH-001` | Restore a saved session |
| `VRS-AUTH-002` | Look up or verify account data |
| `VRS-AUTH-003` | Save the sign-in session |
| `VRS-AUTH-004` | Create an account |
| `VRS-AUTH-005` | Load an account after sign-up |
| `VRS-AUTH-006` | Save the sign-up session |
| `VRS-AUTH-007` | Sign out |
| `VRS-AUTH-008` | Incorrect email or password |
| `VRS-SET-001` / `VRS-SET-002` | Save / load theme preference |
| `VRS-ACCOUNT-001` | Update account details or password |
| `VRS-ACCOUNT-002` | Change account role |
| `VRS-ACCOUNT-003` | Load account details |
| `VRS-DEST-001` | Load destinations |
| `VRS-DEST-002` | Save a destination |
| `VRS-DEST-003` | Delete a destination |
| `VRS-UNIT-001` | Load units |
| `VRS-UNIT-002` | Refresh units |
| `VRS-UNIT-003` | Save a unit |
| `VRS-UNIT-004` | Delete a unit |
| `VRS-UNIT-005` | Select a unit image |
| `VRS-UNIT-006` | Clean up an unused unit image |
| `VRS-RENT-001` | Load rental requests |
| `VRS-RENT-002` | Submit a rental request |
| `VRS-RENT-003` | Approve or deny a request |
| `VRS-RENT-004` | Load completed or assigned rentals |
| `VRS-RENT-005` | Update a rental status |
| `VRS-DRIVER-001` | Load driver information |
| `VRS-FEEDBACK-001` / `002` | Load / submit experience feedback |
| `VRS-NOTIFY-001` / `002` | Send an email / resolve notification recipients |

## Troubleshooting

| Symptom | Check |
| --- | --- |
| API does not start | Confirm `API_JWT_SECRET` is present and at least 32 characters. Check that MySQL variables are complete and `PORT` is available. |
| `/health` works but `/health/database` fails | Check the database hostname, port, user, password, database name, TLS settings, and Railway service references. |
| `ER_NO_SUCH_TABLE` or database query errors | The base application schema must be imported; this repository does not create core business tables. Confirm the API points at the intended database. |
| Flutter reports connection refused | Check the API is running and `API_BASE_URL` matches where Flutter runs: `localhost` for web/desktop, `10.0.2.2` for the Android emulator, or the host's LAN IP for a physical device. |
| Login/session unexpectedly expires | API tokens last 24 hours. Sign in again; confirm the browser origin/device has not changed if local session storage appears missing. |
| Password reset or notification email fails | Confirm the selected provider variables and sender are valid. Railway Trial/Hobby/Free blocks SMTP; use Gmail API over HTTPS or Resend. Check API runtime logs for provider diagnostics. |
| Gmail API returns an OAuth error | Check all four Gmail API variables, that the refresh token belongs to `GMAIL_ADDRESS`, that Gmail API is enabled, and that the granted scope is `gmail.send`. Testing-mode tokens expire after seven days. |
| Resend rejects the sender | Verify the domain in Resend and make sure `EMAIL_FROM` uses that verified domain. |
| Unit-image upload fails | Configure Cloudinary credentials and `CLOUDINARY_FOLDER`; uploads accept JPEG, PNG, and WebP up to 5 MB. |
| Account reset table permission errors | Grant the API MySQL user permission to create and modify the auxiliary tables, then retry. |
| Rental decision fails a MySQL status check | Inspect `SHOW CREATE TABLE rents_completed;` and update its existing check constraint to include all statuses listed above. |

## App artwork

Assets are in `lib/assets/`. `background1.jpg` is used for authentication,
`background2.jpg` for manager/admin/driver accounts, and `background.jpg` for
other signed-in accounts. `icon.png` is the in-app logo. To regenerate the
Android launcher icon after replacing `app_icon.png`, run:

```bash
dart run flutter_launcher_icons
```
