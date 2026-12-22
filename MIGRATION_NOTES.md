# Migration Notes - Private Gems to Public Gems

## Completed Changes

1. Removed repository access entries from `.devcontainer/devcontainer.json`.
2. Updated Codespaces and private-gems notes for public dependencies.
3. Replaced MakeupArtist with FlatPack in the dummy app dependency, views, layouts, and Tailwind sources.
4. Pinned the dummy app to FlatPack `v0.1.133` in `test/dummy/Gemfile` and its lockfile.
5. Regenerated the dummy app bundle and completed the FlatPack installation work.

## Current Requirements

- Ruby 3.3 or newer
- Rails 8.1 or newer
- Public RubyGems and GitHub access for dependency installation
- No private gem credentials for the template dependencies

## Verification

Install both bundles and run the complete gem and dummy app test path:

```bash
bundle install
BUNDLE_GEMFILE=test/dummy/Gemfile bundle install
bundle exec rake test:all
```

Run the dummy app from its directory for browser verification:

```bash
cd test/dummy
bin/dev
```

Use the [FlatPack repository](https://github.com/bowerbird-app/flatpack) and the live FlatPack demo linked from the top-level README for current component documentation.

## Email OTP authentication

### Dependencies

- `recording_studio_cache` 0.5+ (OTP issue/resend cooldown via `RecordingStudioCache::RateLimiter`)
- ActionMailer, with a from address (`RecordingStudioUser.config.mail_from`, or the host mailer default)
- `recording_studio_notifications` 0.25.0 or newer, optional, and only for lockout emails. Install it together with Users 0.47.0. Without it, codes and sign-in links still email and lockout emails are skipped.

### Migrations

Run the migrations generator after upgrading:

```bash
bin/rails generate recording_studio_user:migrations
bin/rails db:migrate
```

New templates:

1. **`add_registered_with_to_users`** — adds `registered_with` (`password` or `otp`) with a check constraint. Backfills existing rows to `password`. If `authentication_method` is still present, it is renamed instead.
2. **`add_devise_confirmable_to_users`** — adds Devise confirmable columns. Backfills `confirmed_at` for existing users so password accounts stay signed-in.
3. **`create_recording_studio_user_otp_challenges`** — stores hashed OTP codes, expiry, attempts, and encrypted delivery ciphertext. Open challenges (not consumed, not revoked) also have a partial unique index on `(user_id, purpose)`.
4. **`add_open_otp_challenge_index`** — adds that partial unique index when the challenges table already exists. It does nothing if the index is already there.
5. **`add_target_email_to_recording_studio_user_otp_challenges`** — adds nullable `target_email` for email-change codes. It does nothing when the column is already there. `create_recording_studio_user_otp_challenges` also adds the column for a fresh install.

The host users table needs a case-insensitive unique index on `email`. A unique index on `LOWER(email)` is the usual shape. `create_unconfirmed_user!` rescues a unique violation and returns the row that won.

OTP rate limits, password sign-in, and password reset read and increment `Rails.cache` through `RecordingStudioCache::RateLimiter`. Use a shared, atomic store (Redis or Memcached). A memory store or a null store cannot enforce the limits across processes. The app warns at boot when one-time codes are on and the cache is one of those, and it warns on every boot for the password limits.

5. **`allow_blank_profile_surname_and_time_zone`** — lets Profile `last_name` and `time_zone` be null so a one-word name can be stored without inventing a surname or time zone.

Enabling OTP does not require the notifications gems. Run the Users OTP migrations above. Users 0.47.0 has no migration. Codes and sign-in links need ActionMailer and a from address. Lockout emails need `recording_studio_notifications` 0.25.0 or newer. Preference rows for `registration_otp`, `login_otp`, `sign_in_link`, and `sign_in_lockout` are unused. Leave them, or remove them in the host app.

### Enable after migrate

```ruby
RecordingStudioUser.configure do |config|
  config.otp_enabled = true
  config.otp_registration_enabled = true
  config.otp_login_enabled = true
  config.registration_authentication_methods = %i[password otp]
end
```

`otp_enabled` must stay `false` until migrations have run; the engine validates schema on boot when OTP is on.

### Change email

`config.email_change_enabled` defaults to `false`. After `add_target_email_to_recording_studio_user_otp_challenges` has run, opt in:

```ruby
RecordingStudioUser.configure do |config|
  config.email_change_enabled = true
end
```

While it is false, Change email stays off the profile page nav. Edit Profile still shows the current address in a disabled field. `GET` and `POST` `/profile/email`, `/profile/email/verify`, and `/profile/email/resend` respond with 404 and do not issue a code or change `users.email`.

### Profile phone number

`0.55.0` requires FlatPack `0.5.13` or newer. It adds `phone_country`, `phone_number`, and `show_phone_number` on `recording_studio_user_profiles`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`. The migration does nothing when a column is already there. `config.profile_phone_enabled` defaults to false. Set it to true to edit the number and choose whether `RecordingStudioUser.public_phone_for` returns it.

### Profile description

`0.52.0` adds a nullable `description` text column on `recording_studio_user_profiles`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`. The migration does nothing when the column is already there. Edit Profile writes it. `record_profile!` without `:description` leaves the existing value. Signup pending hashes and the API/MCP profile schemas do not include it.

### Change or set a password

`0.51.0` adds no migration. `config.password_change_enabled` defaults to `false`. Opt in when the challenges table is already present:

```ruby
RecordingStudioUser.configure do |config|
  config.password_change_enabled = true
end
```

While it is false, Change password and Set password stay off the profile page nav. `GET` and `POST` `/profile/password`, `/profile/password/verify`, and `/profile/password/resend`, and `GET`, `POST`, and `PATCH` `/profile/password/new`, respond with 404 and do not issue a code or change `encrypted_password`. The label is **Change password** when a password is already stored, and **Set password** when it is blank. The code purpose is `password_change`. Entering the code consumes that challenge and opens a 10-minute grant. `/profile/password/new` saves the password and sets `verified_at` on the existing challenge row. That column was already on `recording_studio_user_otp_challenges`. There is no new column. After an OTP account sets a password, that password works for sign-in and reset. `registered_with` does not change.

### Route mapping

Mount password and OTP auth with the host helper (dummy and new installs use this):

```ruby
devise_for :users,
           skip: %i[sessions registrations passwords],
           controllers: {
             confirmations: "recording_studio_user/auth/confirmations",
             omniauth_callbacks: "recording_studio_user/omniauth_callbacks"
           }
recording_studio_user_auth_for :users
```

| Path | Purpose |
| --- | --- |
| `GET /users/sign_in` | Provider chooser, or the email page when no provider is configured |
| `GET /users/sign_in/email` | Email field and Continue |
| `POST /users/sign_in` | Continue: store email, then password or OTP verify per `primary_login_type` |
| `GET/POST /users/sign_in/password` | Password screen / submit (`user_session`) |
| `GET /users/sign_up` | Provider chooser, or the email page when no provider is configured |
| `GET /users/sign_up/email` | Email field and Continue. Keeps `variant` |
| `POST /users/sign_up` | Continue: store email, then password or OTP verify per `primary_login_type` |
| `GET/POST /users/sign_up/password` | Password screen / submit (`user_registration`) |
| `GET/POST /users/sign_up/otp` | Start OTP registration (deep link) |
| `GET/POST /users/sign_up/verify` | Enter registration code |
| `POST /users/sign_up/resend` | Resend registration code |
| `GET/POST /users/sign_in/otp` | Start login OTP (deep link) |
| `GET/POST /users/sign_in/verify` | Enter login code |
| `POST /users/sign_in/resend` | Resend login code |
| `POST /users/otp/start` | Start a code for an email the caller already has (`recording_studio_user_otp_start`) |
| `GET/POST /users/otp/challenge` | Code-only page / submit (`recording_studio_user_otp_challenge`) |
| `POST /users/otp/resend` | Resend that code |
| `GET/POST /users/password` | Request a password reset |
| `GET /users/password/edit` | Choose a new password from the emailed reset link |
| `PUT/PATCH /users/password` | Save the new password |

Hosts using Devise `:confirmable` should map confirmations as shown so the
resend-confirmation screen shares the Users auth chrome.

### Return path

Pass `return_to` on the sign-in or sign-up URL when another gem needs the person back after auth. The same parameter is accepted on password, one-time code, password reset, confirmation, and the OAuth start. OAuth stores it in the session and does not put it on the provider URL.

```ruby
recording_studio_user_sign_in_path(return_to: "/messages/42/join")
RecordingStudioUser.auth_url_for(:sign_up, return_to: "/messages/42/join", popup: true)
```

The path must start with one `/`. One percent-decoding applies, and anything longer than 2048 characters is dropped. On the path (before `?` or `#`), `//`, `/\`, a backslash, a scheme, a host, userinfo (`@`), control characters, whitespace, and unicode slashes are dropped. The query and fragment may include `//`, `:`, `@`, `+`, and `=`. They are still dropped for a backslash, control characters, whitespace, or a unicode slash. Prefer a url-safe token. The person lands on the default page when the value is dropped.

Put a signed, purpose-scoped token in your return path. About 15 minutes is a good lifetime. On return, check authorization and finish with an idempotent POST. Users does not call back into the caller.

`popup=1` renders a completion page that posts `{ type: "recording_studio_user:signed_in" }` to the opener, then closes. Listen for that type, check `event.origin`, and reload. Set `config.popup_opener_origins` when the embed is on another origin. Auth screens send `X-Frame-Options: DENY` and `frame-ancestors 'none'`.

`primary_login_type` defaults to `:email` (password on the second screen). Set `:otp` only when OTP is fully enabled. Password screens work with OTP off. Direct OTP paths are not drawn while `otp_enabled` (or the matching registration / login OTP flag) is false — set those flags in the initializer before routes draw.

`POST /users/otp/start` is for a caller that already collected an email. Send `email`, `return_to`, and optional `popup=1` in the body with the CSRF token. `RecordingStudioUser.start_otp_challenge!(request:, email:, return_to:, popup:)` does the same work from a host controller. The code page does not take the email in the URL. A new address creates an account only when OTP registration is on. `after_registration` runs for that new account. The response matches for a known address and an unknown one. The route is not drawn when OTP is off.

The same three routes also answer a modal on this host. Render `RecordingStudioUser::OtpCodeForm` in your modal. POST with `Turbo-Frame: recording_studio_user_otp_inline` to swap that frame, or `Accept: application/json` for `{ "ok": true, "return_to": "...", "csrf_param": "authenticity_token", "csrf_token": "..." }` after a valid code. Sign-in rotates the session, so use that fresh token on the next POST. The frame script also writes it into the page's `csrf-param` and `csrf-token` meta tags when they exist. Configured `signup_notice_partials` render above Continue. A valid code finishes the account with no extra parameter. A foreign `Origin` is forbidden. No CORS header is set. A POST with neither header still uses the full code page.

## Recording Studio 6.1 layout

`RecordingStudio::UsesDefaultLayout` is gone. `config.layout` on this gem is `nil` unless the host sets it. Signed-in and signed-out Users controllers call `recording_studio_layout { RecordingStudioUser.configuration.layout }`. Confirmations and passwords include `RecordingStudio::ControllerLayout` because they inherit from Devise. Signed-out auth keeps `auth/_shell` as an in-page wrapper (logo above heading, no page nav). There is no `layouts/recording_studio_user/auth`.

Page chrome on the rebuilt default template:

- `content_for :title` is the document title and the only `<h1>` on signed-in screens. Auth screens skip it so the logo can sit above the heading.
- `flat_pack_page_nav` draws Back to My Profile on profile edit and sign-in methods. Profile show draws FlatPack's history Back button and does not pass `anchor_href`. The sign-in code page does not draw a close or home link. Auth screens skip page nav.
- `register_page_nav` draws right-hand actions.
- `recording_studio_page_nav` and the old `:page_nav_back_*` / `:page_nav_anchor_*` slots are gone.

Register `RecordingStudioAttachable::Attachment`. Do not register Library or Placement. Attachable 0.22 dropped those recordables.

Profile images need Attachable >= 0.46.0. Copy its slot migration and migrate before booting this version:

```bash
bin/rails recording_studio_attachable:install:migrations
bin/rails db:migrate
```

That adds a nullable `slot` string on `recording_studio_attachable_attachments`. Existing avatar rows stay `slot: nil`. This gem does not ship its own migration for that column. There is no Users table change.

Edit Profile uses two `FlatPack::ImageInput::Component` fields (FlatPack >= 0.5.7). The photo direct-uploads with `slot=avatar` and the form submits `profile_image[signed_blob_id]`, `profile_image[file]`, or `profile_image[remove]`. The cover does the same with `slot=background` and `profile_background_image`. `assign_profile_image!` / `assign_profile_background_image!` attach or replace. `remove_profile_image!` / `remove_profile_background_image!` clear a saved file. Reading the photo falls back to a legacy `slot: nil` image when the avatar slot is empty. Replacing or removing that row records it on the avatar slot and keeps the same attachment recording. Do not write attachment rows from the controller.
