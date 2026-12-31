# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.60.0] - 2026-12-31

### Changed

- Development and dummy Gemfiles pin Recording Studio `v7.17.0`, FlatPack `v0.5.42`, Accessible `v0.71.0`, Admin `v2.35.0`, API `v1.34.0`, Attachable `v0.50.0`, Cache `v0.11.0`, Icons `v0.6.0`, Logs `v0.10.0`, Metrics `v0.12.0`, Moveable `v6.2.0`, Notifications `v0.33.0`, Orderable `v0.13.0`, and Trashable `v1.4.0`. Dummy also pins Notifications Email `v0.9.0` (`~> 0.9`), Notifications Push `v0.13.0` (`~> 0.13`), Site Settings `v0.7.1` (`~> 0.7`), Terms and Conditions `v0.36.0` (`~> 0.36`), Publishable `v1.19.0`, Root Switchable `v0.23.0`, OAuth `v0.30.0` (`~> 0.30`), and MCP `v0.58.0` (`~> 0.58`). These pins are development and test dependencies. Gemspec runtime floors are unchanged, so host runtime ranges do not change.
- Dummy API initializer sets `config.root_type` (`Workspace` on the public API, `AdminRoot` on operations) and drops `api_management_authorization_required` for API 1.26. Dummy installs Admin home widgets, Trashable `trash_root` and retention tables, Orderable position, MCP usage and event-delivery tables, and Publishable `first_published_at`.
- Security: lockfile-only dependency updates (root: debug 1.11.1 → 1.13.3, nokogiri 1.19.7 → 1.20.0, puma 8.1.3 → 8.2.1, rdoc 8.1.0 → 8.2.0, simplecov 1.3.2 → 1.3.3; dummy: bootsnap 1.26.1 → 1.27.1, debug 1.11.1 → 1.13.3, kamal 2.12.0 → 2.13.0, nokogiri 1.19.7 → 1.20.0, puma 8.1.3 → 8.2.1, rdoc 8.1.0 → 8.2.0).

### Upgrade notes

- Bump to `0.60.0`. No Users migration.
- Gemspec floors stay the same. Hosts that follow the development GitHub tags should move to the pins above.

## [0.59.0] - 2026-12-23

### Added

- Opt-in headless OTP registration. `config.headless_registration_enabled` defaults to `false`. When that flag, `otp_enabled`, and `otp_registration_enabled` are on, `POST {mount_path}/headless/registrations` and `POST {mount_path}/headless/registrations/verify` accept JSON, reuse the existing OTP registration lifecycle, and return JSON. The start response is the same for a new address and for an address that cannot register. Verify failures share one `422`. Success confirms the user and creates the Profile. It does not sign the client in.

### Upgrade notes

- Bump to `0.59.0`. No Users migration.
- Leave `headless_registration_enabled` false unless a CLI or agent must register without a browser. Turning it on also needs OTP registration.
- Browser sign-in, sessions, invites, password signup, and existing accounts stay as they are.

## [0.58.0] - 2026-12-22

### Added

- When `recording_studio_notifications` 0.32.0 or newer is installed, a completed password, OTP, OAuth, invite, or email-proof registration sends the optional admin notice `new_user_registration`. Admins choose channels and cadence, or turn it off. The notice links to the Users admin screen when Admin is mounted. Hosts without Notifications, or without an AdminRoot, skip the notice. A delivery failure does not undo the new account.

### Changed

- Runtime Admin requirement is `>= 2.34.0`, `< 3`. Development and dummy pin Admin `v2.34.0`. Dummy pins notifications `v0.32.0`. Dummy pins Terms and Conditions `v0.28.3` so Admin screen widgets keep rendering.

### Upgrade notes

- Bump to `0.58.0`. No Users migration.
- Install Admin `2.34.0` or newer.
- To send the new-registration notice, install `recording_studio_notifications` `0.32.0` or newer and keep an AdminRoot that Accessible can resolve. Translate `recording_studio_user.notifications.new_user_registration`.
- Sign-in, sessions, and existing accounts are unchanged. `create_user!` and the operations create API still do not send this notice.

## [0.57.1] - 2026-12-22

### Changed

- My Profile (`/recording_studio_users/profile`) draws FlatPack's default history Back button on the left via `flat_pack_page_nav(round: true, style: :default)`. Right-hand **Edit** / **Change email** / **Change password** / **Sign-in methods** stay on `register_page_nav`. There is still no Close X (`anchor_href` is not passed).

### Upgrade notes

- Bump to `0.57.1`. No migration.
- Hosts that override `profiles/show.html.erb` and want the same chrome should call `flat_pack_page_nav(round: true, style: :default)` without `anchor_href`.

## [0.57.0] - 2026-12-21

### Added

- Opt-in admin impersonation via `pretender` `~> 1.0`. `config.impersonation_enabled` defaults to `false`. A site admin in AdminRoot can start from the Users screen. `current_user` becomes the other person and `true_user` stays the admin. Stop works from any screen. Signing out clears the impersonation session. `recording_studio_user_impersonation_banner` shows who is being viewed and a **Stop impersonating** button.
- The Users screen search field matches email and profile name, ignoring case.

### Upgrade notes

- Bump to `0.57.0`. No migration. Sign-in, sessions, and accounts are unchanged until a host sets `config.impersonation_enabled = true`.
- Add `pretender` `~> 1.0` (the gemspec already depends on it).
- Translate `recording_studio_user.admin.impersonation`.
- Call `recording_studio_user_impersonation_banner` in the layout that should show the banner.
- `after_impersonate_path` and `after_stop_impersonating_path` accept an internal path or a callable. External URLs are rejected.
- `on_impersonation_start` and `on_impersonation_stop` receive `true_user:`, `impersonated_user:`, and `controller:`. Use them for `AdminAuditLog`. `RecordingStudioRootSwitchable::Selection` is per actor, so clear a session-cached root only if the host stores one.

## [0.56.1] - 2026-12-21

### Changed

- Forgot password for an active OTP-only account (registered with a code, no password set) sends a sign-in code, shows **Please sign in with the code that we sent.**, and opens `/users/sign_in/verify` with the address in session. After that code signs them in, they land on the profile password page to set a password. Password accounts, unknown addresses, unconfirmed or code-locked OTP-only accounts, and a spent reset or code limit keep the previous reset response.

### Security

- Gem and dummy lockfiles move `action_text-trix` to 2.1.21 (`GHSA-9r93-g3mq-3hqw`, `GHSA-gvfx-pgvh-w672`), `crass` to 1.0.10 (`GHSA-cpc4-vxpc-8mf7`, `GHSA-r354-rvfx-wqvc`), `jwt` to 3.5.0 (`GHSA-gp6v-qjfx-hrxc`), and `omniauth` to 2.4.3 (`GHSA-hrv3-7rwv-g99h`). These advisories also apply to main. This gem pins `omniauth` to `~> 2.1` and does not pin the other three.

### Upgrade notes

- Bump to `0.56.1`. No migration.
- Translate `recording_studio_user.auth.sign_in_with_sent_code`.
- Setting a password after that sign-in uses the profile password page, so `password_change_enabled` needs to be true for that landing page.

## [0.56.0] - 2026-12-21

### Added

- Sign-in code verification shows **Use password instead** when `primary_login_type` is `:otp` and `password_change_enabled` is true. The control opens `/users/sign_in/password` and keeps the pending email in session. Sign-up verification is unchanged. Hosts that leave `password_change_enabled` false do not show the link.
- `/users/sign_in/password?email=` accepts a plain address, stores it as the pending sign-in email, and shows that address under the title. A missing or invalid `email` still starts from the email screen when no pending email is in session.

### Upgrade notes

- Bump to `0.56.0`. No migration.
- Translate `recording_studio_user.sessions.use_password_instead`.

## [0.55.0] - 2026-12-18

### Added

- Optional international phone number on Profile. `config.profile_phone_enabled` defaults to false. Set it to true after the phone migration.
- Columns on `recording_studio_user_profiles`: `phone_country` (nullable ISO alpha-2), `phone_number` (nullable E.164), and `show_phone_number` (boolean, default false).
- Edit Profile uses `FlatPack::PhoneInput` and a visibility switch when the flag is on. My Profile shows the number to the owner, with **Hidden** when the switch is off.
- `RecordingStudioUser.public_phone_for` returns the number only when the flag is on and `show_phone_number` is true.
- The public profile payload includes `show_phone_number` when the flag is on, and includes `phone_number` only when that switch is on. The operations users payload includes the number for site admins even when the switch is off.
- `phone_number` is filtered from logs.

### Upgrade notes

- Bump to `0.55.0` and require `flat_pack` >= 0.5.13. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`.
- That adds `phone_country`, `phone_number`, and `show_phone_number` on `recording_studio_user_profiles`. The migration does nothing when a column is already there.
- Leave `config.profile_phone_enabled` false to keep Edit Profile, My Profile, and the profile API free of phone fields. The API schema reads the flag at boot.
- `record_profile!` keeps an existing number when the phone keys are omitted. Pass a blank `phone_number` to clear it.
- Translate `recording_studio_user.profile.phone_number`, `recording_studio_user.profile.show_phone_number`, `recording_studio_user.profile.phone_hidden`, `recording_studio_user.profile.errors.phone_number`, and `recording_studio_user.profile.errors.phone_country`.

## [0.54.0] - 2026-12-18

### Added

- Site admins can invite a user from the Users screen. The email links to the normal sign-in page and fills in the address. There is no invite token.
- The account stays unconfirmed, with `registered_with: otp` and `invited_at` set, until the person enters a one-time code. That sign-in works when public OTP registration is off. A new address still gets the generic notice and no account.
- An address that already has an account is rejected and not emailed. An unconfirmed address is reused and the invite is sent again. Resending moves `invited_at`, which is what `cleanup_otp` uses for the retention window.

### Upgrade notes

- Bump to `0.54.0`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`.
- That adds a nullable `invited_at` datetime on `users`. The migration does nothing when the column is already there.
- Invites need `otp_enabled` and `otp_login_enabled`. They do not need `otp_registration_enabled`.
- Translate the `recording_studio_user.admin.invites` and `recording_studio_user.invite` keys.

## [0.53.0] - 2026-12-18

### Added

- Persistent sign-in on password, email code, sign-in link, and OAuth. `config.remember_me_on_sign_in` defaults to true and sets Devise `remember_me` before `sign_in`. The cookie lifetime stays on the host Devise config (`remember_for`, `extend_remember_period`, `expire_all_remember_me_on_sign_out`, `rememberable_options`).
- A `remember_token` string column on `users`, with a unique index, so passwordless accounts can be remembered. The migration does nothing when the column or index is already there.
- Sign-out clears `remember_token`. A password change, a password reset, and a completed email change clear it, so other remembered browsers stop. This browser gets a new cookie when the flag is on and the account stays signed in. A password reset sets that cookie only when Devise signs the account back in.
- Production hosts should set `config.force_ssl = true`, or `secure: true` in Devise `rememberable_options`, so the remember cookie is sent only over HTTPS.
- `remember_token` is filtered from logs, blocked from profile extras, and refused by API serialization.

### Upgrade notes

- Bump to `0.53.0`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`.
- That adds a nullable unique `remember_token` on `users`.
- Set `config.remember_me_on_sign_in = false` to skip the cookie. The sign-in form still has no Remember me field.
- A host that signs in before the migration still remembers password accounts through the password salt. Passwordless sign-in waits for the column and does not raise.
- `remember_created_at` was already part of Devise rememberable. This release adds the token column beside it.

## [0.52.0] - 2026-12-18

### Added

- Optional Profile `description` (nullable text, max 500 characters after strip). Blank stores as `nil`.
- Edit Profile has an **About you** textarea. My Profile shows that bio on the card when it is present, as plain text with line breaks kept and HTML escaped.
- `record_profile!` writes `description` only when that key is in the call. A name-only revise keeps the existing bio.

### Upgrade notes

- Bump to `0.52.0`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`.
- That adds a nullable `description` text column on `recording_studio_user_profiles`. The migration does nothing when the column is already there.
- Signup pending profile hashes and the API/MCP profile schemas are unchanged. Pass `description:` to `record_profile!` or submit it from Edit Profile.
- Translate `recording_studio_user.profile.description`, `recording_studio_user.profile.description_placeholder`, and the updated `recording_studio_user.profile.subtitle` / `subtitle_with_language` keys.

## [0.51.0] - 2026-12-17

### Added

- Change or set a password from the profile page nav when `config.password_change_enabled` is true. The default is `false`. The label is **Change password** when the account already has a password, and **Set password** when `encrypted_password` is blank.
- Three screens: send a code to the current address (`/profile/password`), enter that code (`/profile/password/verify`), then choose the new password (`/profile/password/new`).
- `password_change` one-time code purpose on the existing challenges table. No new migration. Verifying the code consumes the challenge and opens a 10-minute session grant for that user and challenge. Saving the password sets `verified_at` on that row so the grant cannot be replayed. The row stays.
- `password.changed.recording_studio_user` after the update commits, with `user_id` and `action` (`:set` or `:changed`). A notice goes to the account email.
- An OTP account that has set a password can sign in with it and can request a password reset. `registered_with` stays as it was.

### Upgrade notes

- Bump to `0.51.0`. There is no migration.
- Set `config.password_change_enabled = true` to opt in. While it is false, Change password and Set password are absent from the page nav and `/profile/password`, `/profile/password/verify`, `/profile/password/resend`, and `/profile/password/new` respond with 404 before sign-in, a code, or a password write.
- The screen needs the existing `recording_studio_user_otp_challenges` table, including `verified_at`. It works with `otp_enabled` and OAuth on or off.
- A direct visit to `/profile/password/new` without a current grant returns to the send-code screen. A short, blank, or mismatched new password re-renders that screen and keeps the grant.
- Saving the password clears the grant. `verified_at` on the consumed challenge makes a replayed session cookie fail. `OtpRateLimiter` counts cache keys, not challenge rows, so the row is not deleted.
- This session stays signed in. Other sessions stop working because the password salt changed.
- Translate `recording_studio_user.profile.change_password`, `recording_studio_user.profile.set_password`, the `recording_studio_user.profile.password_change` keys, `recording_studio_user.profile.password_changed`, `recording_studio_user.otp.password_change_heading`, and `recording_studio_user.otp.password_change_intro`.

## [0.50.0] - 2026-12-17

### Added

- Change email from the profile page nav when `config.email_change_enabled` is true. The default is `false`. Edit Profile shows the current address in a disabled field below Last name. A signed-in owner enters a new address, confirms the code sent there, and the account email updates.
- `email_change` one-time code purpose. The challenge stores `target_email`. `IssueOtp` and `resend_otp!` accept `target_email:`.
- `email.changed.recording_studio_user` after the update commits, with `user_id`, `previous_email`, and `email`.
- A notice to the previous address when the email changes.

### Upgrade notes

- Bump to `0.50.0`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`.
- That adds a nullable `target_email` string on `recording_studio_user_otp_challenges`. The new migration does nothing when the column is already there. Fresh installs also get it from `create_recording_studio_user_otp_challenges`. There is no users table change.
- Password accounts enter their current password. Accounts with no password do not see that field. A duplicate address is a validation error.
- Hosts using Devise `:reconfirmable` get the new address on `email` immediately. The gem calls `skip_reconfirmation!` when that method exists.
- Set `config.email_change_enabled = true` after the `target_email` migration. While it is false, Change email is absent from the page nav and the email-change routes respond with 404.
- The screen is available whether or not OAuth or `otp_enabled` is on. It still needs the challenges table.

## [0.49.1] - 2026-12-17

### Fixed

- Auth screens sit in the upper part of the page. `auth/_shell` pads the column with `pt-[min(18vh,9rem)]` and `pb-12`, and keeps `flex w-full justify-center`. The logo stays on that top padding when a later step is taller or shorter. A host header above the shell leaves the page at the height of the header plus the form.

### Upgrade notes

- Bump to `0.49.1`. No host action is required.

## [0.49.0] - 2026-12-17

### Added

- Profile cover image on the `background` attachment slot, with `attach_profile_background_image!`, `replace_profile_background_image!`, `assign_profile_background_image!`, `remove_profile_background_image!`, and `profile_background_image_recording_for`.
- Edit Profile uploads, replaces, and removes that cover beside the circular photo.
- Profile show is a centered card: cover banner, circular photo overlapping the banner, then name, email, time zone, and language. The cover ring follows the circle, and that line stays visible under the name.

### Changed

- Profile images use Attachable named slots. The photo is the `avatar` slot (`cardinality: :one`). The cover is the `background` slot. Each upload still allows `image/*`.
- Runtime dependencies are `recording_studio_attachable` >= 0.46.0, < 1 and `flat_pack` >= 0.5.7. Development pins Attachable `v0.46.0` and FlatPack `v0.5.7`.
- Photo and cover URLs use a resized variant when libvips loads, and the original file when it does not. Boot does not require libvips.

### Upgrade notes

- Bump to `0.49.0`. No Users migration.
- Require `recording_studio_attachable` >= 0.46.0 and `flat_pack` >= 0.5.7.
- Run `bin/rails recording_studio_attachable:install:migrations` and `bin/rails db:migrate`. That adds a nullable `slot` column on `recording_studio_attachable_attachments`. Existing avatar rows stay `slot: nil`. The task also copies any other Attachable migrations that are not in the app yet.
- Reading the photo uses the `avatar` slot, then a legacy blank-slot image when that slot is empty. Replacing or removing the legacy image records it on the `avatar` slot and keeps the same attachment recording. A cover upload does not replace the photo, and the cover does not fall back to a blank slot.
- Edit Profile also accepts `profile_background_image[signed_blob_id]`, `profile_background_image[file]`, and `profile_background_image[remove]`. Direct uploads must use the matching `slot`.
- Auth screens store a safe `return_to` in the session and remove the parameter before the response. FlatPack 0.5 does not copy it onto the next auth redirect.

## [0.48.0] - 2026-12-16

### Changed

- Sign-in and sign-up open on the configured OAuth providers. **Continue with email** sits under those buttons and opens `/users/sign_in/email` or `/users/sign_up/email`, which has the address field and **Continue**. Continue still posts to `/users/sign_in` or `/users/sign_up`.
- With no OAuth provider configured, `/users/sign_in` and `/users/sign_up` render that email page.
- `recording_studio_user/omniauth/continue_with_providers` renders the provider buttons only.
- Signup notices, including the terms line, are centered on the auth screens.

### Upgrade notes

- Bump to `0.48.0`. No Users migration. Sign-in, sessions, and stored accounts do not change.

## [0.47.5] - 2026-12-16

### Removed

- Profile show, profile edit, sign-in methods, and the sign-in code page no longer render a close X. A home or close link belongs in the host layout.

### Changed

- Back to My Profile on profile edit and sign-in methods uses `flat_pack_page_nav` with `with_back`.

### Upgrade notes

- Bump to `0.47.5`. No Users migration. Add a home or close link in the host layout if you want one. Change a host override that references `recording_studio_user.profile.close`.

## [0.47.4] - 2026-12-14

### Changed

- Sign-in codes in email (HTML and text) are six digits with no dash, such as `333333`. A pasted `333-333` still verifies.

### Security

- Dummy lockfile moves `addressable` to 2.10.0 (ReDoS and URI parsing advisories published 2026-12-14, including `CVE-2026-141527` / `GHSA-grhv-8jgq-r74x`). This gem does not pin `addressable`.

### Upgrade notes

- Bump to `0.47.4`. No Users migration. Hosts that copy the emailed code with the old dash still work.

## [0.47.3] - 2026-12-09

### Fixed

- Edit Profile saves an avatar posted as `profile_image[file]`. The form is multipart. The photo is attached to the current Profile recording after that profile is revised, and it is still there when the page is loaded again. A content type or size rejection renders the edit screen with the error.

### Upgrade notes

- Bump to `0.47.3`. No Users migration. Direct upload of `profile_image[signed_blob_id]` is unchanged.

## [0.47.2] - 2026-12-07

### Changed

- `profile_for` and `profile_recording_for` remember the kept Profile recording for each user until the request ends. Repeated names on a page reuse that recording. A record, revise, or revert drops it, so the next read in that request loads the current snapshot.

### Upgrade notes

- Bump to `0.47.2`. No Users migration. Names are unchanged. There is nothing to configure. This memory is the request, not `Rails.cache` or Valkey.

## [0.47.1] - 2026-12-04

### Added

- Public API `GET`/`PATCH users/:id/profile` (`profile_show`, `profile_update`) using the same handlers as operations. Public callers may show and update only the profile owned by `AccessGrant#owner`. Operations still uses AdminRoot `:view` / `:edit`. Email stays read-only (`422`).

### Upgrade notes

- Bump to `0.47.1`. No Users migration. Users list/create/show/update stay operations-only. Public profile uses Accessible on the caller's Profile recording after matching `AccessGrant#owner` to the path user.

## [0.47.0] - 2026-12-04

### Changed

- Sign-in codes and sign-in links are sent by `RecordingStudioUser::AuthMailer` with `deliver_now`. The plaintext code and the raw token exist only in that mail. Password sign-up holds the confirmation email until the signup transaction commits. HTML mail is a plain white column. The code is shown in groups of three, such as `000-000`, inside a shaded box. The sign-in link uses Flatpack `EmailButton`. Plain text uses the URL in place of the button. A dashed code still verifies.
- `config.mail_from` sets the From address for those emails. Blank uses the host mailer default.
- Login codes are email only. `otp_login_channels` and `otp_registration_channels` are removed.
- `otp.delivered.recording_studio_user` fires when the message is sent. `otp.delivery_queued.recording_studio_user` is gone.
- Lockout notices are `:sign_in_lockout_otp` and `:sign_in_lockout_password` on Notifications 0.25.0. Email is required.

### Removed

- The `registration_otp`, `login_otp`, and `sign_in_link` notification types, their delivery payload resolvers, and the sign-in-link notification scrub.

### Security

- Development lockfiles move `rack` to 3.2.9 (`CVE-2026-142590`, `CVE-2026-142594`, `GHSA-58mf-c3jj-277p`). The dummy moves `image_processing` to 2.2.2 (`GHSA-jm85-wxjw-3vv5`, `GHSA-v99p-m5vm-fqqc`). These advisories were published on 2026-12-04 and also apply to main, which still locks `rack` 3.2.8. They do not come from the Notifications, Email, or Push pins.

### Upgrade notes

- Drain queued OTP, sign-in-link, and notify jobs before deploying. A queued job from 0.46 still carries the old payload.
- Update the host app's `rack` to 3.2.9 or newer. This gem does not pin `rack`.
- Configure ActionMailer, including a from address (`config.mail_from` or the host mailer default).
- OTP push is gone. Delete `otp_login_channels` and `otp_registration_channels`.
- Subscribe to `otp.delivered.recording_studio_user` instead of `otp.delivery_queued.recording_studio_user`.
- Lockout notices need `recording_studio_notifications` >= 0.25.0, installed together. Notifications stays optional. Without it, codes and sign-in links still email, and lockout emails are skipped.
- Preference rows for `registration_otp`, `login_otp`, `sign_in_link`, and `sign_in_lockout` are unused. Leave them, or remove them in the host app. There is no Users migration.
- Sign-in, sessions, and stored user rows do not change. A code verifies with or without the display dash. The sign-in link table still stores only the digest.

## [0.46.1] - 2026-12-03

### Added

- Operations API `GET users/:id/profile` (`profile_show`) and `PATCH users/:id/profile` (`profile_update`). The payload is `first_name`, `last_name`, `email`, and `avatar` (Attachable `attachment_payload`, or `null` when there is no photo). Name writes reuse `record_profile!`. Email stays read-only (`422`). There is no location field and no avatar write.
- MCP named tools `profile_show` and `profile_update` for those endpoints.

### Upgrade notes

- Bump to `0.46.1`. No Users migration. `users_show` and `users_update` are unchanged. Include `profile_show` and `profile_update` on an operations MCP server if the host wants the profile tools.

## [0.46.0] - 2026-12-03

### Changed

- OTP, sign-in lockout, and sign-in link notifications use the Notifications 0.23.0 key API. A row stores `title_key`, an optional `body_key`, and jsonb `params`. `#title` and `#body` render those keys when the row is read.
- Type registration passes `label_key`. The label is translated when it is read.
- An OTP notification stores `body_key` as nil and leaves the code out of `params`. Email and push still receive the code from `OtpDeliveryPayload` at delivery.
- A sign-in link keeps the sign-in URL on `url` until the email is sent. The mail sentence is built from that URL and `params[:minutes]`. After send, `url` is nil and `params` is `{ "minutes" => expiry_minutes }`.

### Upgrade notes

- Hosts that send OTP or sign-in-link notifications must install Users 0.46.0 and Notifications 0.23.0 or newer in the same deploy.
- Run Notifications migration `20261203010000`. It deletes every notification, delivery, and reply row, then replaces `title` and `body` with `title_key`, `body_key`, and `params`. The migration cannot be reversed. Preference rows stay. Users ships no migration for this release.
- Sign-in, sessions, and stored user rows stay as they are. OTP codes stay off the notification row.

## [0.45.0] - 2026-12-02

### Added

- `RecordingStudioUser.access_eligible?(actor)` returns true only when a user of the configured class is confirmed (`confirmed? == true`). Any other actor, including an OAuth authorization or an API client, is eligible. Sign-in locks and Devise lockable do not count. The return is always `true` or `false`.
- The engine assigns that rule to `RecordingStudioAccessible.configuration.access_actor_eligible` when the hook is still Accessible's default. A callable whose source is not Accessible's configuration file is left alone. Set the hook again from `config.after_initialize` to replace the Users rule.
- Password sign-up stores `first_name`, `last_name`, `time_zone`, and `additional_profile_attributes` in `users.pending_profile_attributes` until the email code is confirmed. Confirmation creates the Profile, bootstraps owner access as that user, and clears the column in one transaction. A failure rolls the confirmation back.
- `recording_studio_user:cleanup_otp` also deletes abandoned unconfirmed password users older than `unconfirmed_user_retention`.

### Changed

- Requires `recording_studio_accessible` `>= 0.64.0`. Development pins Accessible `v0.64.0`.
- `Directory.create_user!(confirm: false)` no longer records a Profile. `confirm: true` (staff API create and connected-account create) still records it immediately.
- An unconfirmed user cannot be granted access, request access, accept an invitation, or bootstrap owner access. `invite_access` for their email stores an email invitation instead of a grant. `record_profile!` still writes the Profile row and skips the owner grant until the user is confirmed.

### Upgrade notes

- Bump to `0.45.0`. Run `bin/rails generate recording_studio_user:migrations` and migrate. The new migration adds nullable jsonb `users.pending_profile_attributes`.
- Hosts that already set `config.access_actor_eligible` in an initializer keep that callable. Leave it unset to use the confirmed-user rule.
- Unconfirmed password accounts have no Profile until the confirmation code succeeds. Names on the admin list, the operations API, and `display_name_for` fall back when the Profile is missing. One-time-code registration and connected-account create are unchanged: the Profile is still recorded when the account is confirmed.

## [0.44.0] - 2026-11-30

### Changed

- The Users admin screen date range uses the FlatPack date range picker and defaults to Last 4 weeks (28 days ending today) when the range is missing or blank. An explicit preset or custom start and end still filters to that range.

### Upgrade notes

- Bump to `0.44.0`. No Users migration. Authorization is unchanged.
- The Users admin screen no longer opens on the last 30 days. A visit with no date params, or with a blank range, shows the last 4 weeks. Pass `start_date` and `end_date`, or `date_range_preset`, to choose another range.

## [0.43.2] - 2026-11-27

### Fixed

- `McpCopy.tool_names(api: :operations)` omits `users-confirmation` when `Metrics.define_confirmation` does not register it. That happens when the users table is missing (empty test DB, host `tailwindcss:build`) or when `confirmed_at` is absent. Recording Studio MCP 0.52.4 raises `unknown tool users-confirmation` if a host splats the old full list. No other Users metric uses that table-exists guard.

### Upgrade notes

- Bump to `0.43.2`. No Users migration. Authorization is unchanged. Hosts that splat `tool_names` on an operations MCP server pick up the shorter list automatically when confirmation is not registered.

## [0.43.1] - 2026-11-27

### Changed

- MCP metric and users CRUD tool descriptions no longer say who may call them. Access stays on the MCP Access line and in Accessible (`AdminRoot` `:view` / `:edit`). OpenAPI still names view or edit access to the admin area.

### Upgrade notes

- Bump to `0.43.1`. No Users migration. Authorization is unchanged. Hosts that scrape MCP descriptions for the old access sentence should use the Access line instead.

## [0.43.0] - 2026-11-25

### Added

- `RecordingStudioUser::McpCopy` registers named MCP tools for `users`, `users_create`, `users_show`, and `users_update` when Recording Studio MCP is loaded. `McpCopy.tool_names(api: :operations)` returns every operations metric tool: `users-total`, `users-signups`, `users-total_over_time`, `users-by_method`, `users-confirmation`, and `otp_challenges-failed_over_time`.
- MCP endpoint titles and descriptions live in `McpCopy`. Dummy MCP 0.35 (and later `register_tool`) has no overlay for catalog metric copy, so metric tool wording is the catalog title and description. API OpenAPI stays plain and still names view or edit access to the admin area.

### Security

- Dummy and gem lockfiles pick up `puma` 8.1.3 (`GHSA-4v6q-hvv7-49h9`, `GHSA-rhww-p99c-hgj9`) and `rack-protection` 4.2.2 (`GHSA-pf75-2v58-7mxg`, `GHSA-r29j-38x9-qr26`, `GHSA-vvhm-j6m8-64cw`). Dummy Brakeman is 8.1.1 so CI is not failing on an outdated scanner. Root and dummy `.ruby-version` are `3.3.14` for CVE-2026-132825 (Brakeman Ruby2Shell).

### Upgrade notes

- Bump to `0.43.0`. No Users migration. Sign-in, sessions, OAuth, OTP, and stored user rows stay as they are. Tool names are unchanged.
- This gem still does not depend on `recording_studio_mcp`. Hosts that skip MCP keep the UI and API only.
- On a named MCP server, include the metric tools with `include_tools *RecordingStudioUser::McpCopy.tool_names(api: :operations)`. Featured In should replace hardcoded `users-total` and `users-signups` with that splat so `users-total_over_time`, `users-by_method`, `users-confirmation`, and `otp_challenges-failed_over_time` are included too.
- Named endpoint tools are `users`, `users_create`, `users_show`, and `users_update`. Include those names if the host wants the operations users CRUD tools instead of relying on metric discovery alone.

## [0.42.1] - 2026-11-20

### Fixed

- New OmniAuth accounts can be created when nobody is signed in. `Directory.create_user!` recorded the Profile with no actor, so the write used `Current.actor`. A provider sign-up has no signed-in actor. Recording Studio 6.5 and newer then raises `RecordingStudio::ActorRequired`. When the caller omits `actor:`, `create_user!` now records the Profile as the new user. Password sign-up, one-time-code registration, and email proof already passed that user. A caller that passes `actor:` (the operations API) still uses that actor.

### Upgrade notes

- Bump to `0.42.1`. No Users migration. No host code change for Google or other provider sign-up.
- `create_user!` without `actor:` records the Profile as the new user. Pass `actor:` when a staff writer should stay on that event. The operations API already does.

## [0.42.0] - 2026-11-19

### Added

- `config.sign_up_variants` names a sign-up headline. Each name maps to i18n keys for `title` and an optional `subtitle`. `recording_studio_user_sign_up_path(variant: :trial)` and `RecordingStudioUser.auth_url_for(:sign_up, variant: :trial)` add `variant` to the link. `return_to` and `popup` still work on that link.
- The sign-up page translates a registered name. An unknown name, a missing key, or text in the query keeps the default title and shows no subtitle. A failed email submit keeps the same title. The link from sign-up to sign-in does not carry the variant.

### Upgrade notes

- Bump to `0.42.0`. No Users migration. Sign-in, sessions, OAuth, OTP, and user data are unchanged.
- Leave `sign_up_variants` unset to keep the default sign-up title. To use a variant, register the name with i18n keys and translate those keys in each locale. Pass `variant:` when you build the sign-up link.

## [0.41.0] - 2026-11-19

### Changed

- Development and dummy Gemfiles pin Recording Studio `v7.8.0`, FlatPack `v0.2.0`, Accessible `v0.58.0`, Admin `v2.20.0`, API `v1.21.2`, Attachable `v0.34.0`, Cache `v0.8.0`, Icons `v0.5.0`, Logs `v0.9.0`, Metrics `v0.10.0`, Moveable `v6.1.0`, and Trashable `v1.3.0`. The dummy app also pins notifications `v0.21.0`, Publishable `v1.5.0`, and Root Switchable `v0.17.0`. Notifications email `v0.5.4`, notifications push `v0.10.0`, site settings `v0.6.0`, Terms and Conditions `v0.22.0`, OAuth `v0.25.0`, and MCP `v0.35.0` stay on their current tags.

### Upgrade notes

- Bump to `0.41.0`. No Users migration.
- Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.
- flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.
- Hosts that mount Recording Studio API need `config/recording_studio_api.yml`. A missing or invalid file raises while the API engine loads. `timeout: 5` matches the API default.
- Hosts on notifications `0.21.0` need that gem's inbox-index and inbound-reply migrations. Hosts on API `1.21.2` need the API client `owner` columns.

## [0.40.0] - 2026-11-19

### Added

- `RecordingStudioUser.code_sign_in_url` and `code_sign_in_path` build a signed link other gems can put in email. The link opens the existing code sign-in for that person, with the email already chosen, and a correct code signs them in. `return_to` is a same-site path. Notifications can point the email footer at notification settings. Messages and Support can pass a conversation or ticket path later.
- The token is a signed message with purpose `recording_studio_user/code_sign_in`. It is bound to the user id, the normalized email, the safe return path, and Devise `authenticatable_salt` when present. An email or password change voids older links. The token does not sign anyone in by itself.
- `GET /users/sign_in/code` stores the token in the session and redirects to the same path without it. A bad, expired, or void link goes to the normal sign-in screen. The same person, already signed in, goes to `return_to` and skips the code. A different signed-in person sees the masked address and can sign out to continue. An unconfirmed person, or login codes that are off, gets the sign-in screen. No account is created.
- `code_sign_in_token` is filtered from logs.
- `code_sign_in_url` and `code_sign_in_path` take optional `title:` and `reason:` i18n keys. The keys are signed into the token. On that path the code screen shows the translated title (or "Enter your code"), "We just sent a code to" the masked address, and the translated reason when the key exists. A missing key falls back and is not shown raw. The "eligible account" notice stays on the normal sign-in screen.

### Upgrade notes

- Bump to `0.40.0`. No Users migration. No host gem pin changes.
- Existing password, OAuth, code, and paused-code sign-in links behave as before. Session rotation on a successful code is unchanged.
- Call `code_sign_in_url` from mail when a gem should land a specific person on a same-site path after a code. Pass `title:` and `reason:` as i18n keys when that screen should name the job. Set the mailer host in `default_url_options`, as with other mail. Login codes must be enabled or the link falls back to the sign-in screen. Normal sign-in copy is unchanged.

## [0.39.0] - 2026-11-19

### Added

- `complete_email_proof!` takes optional `session:`. When the call confirms an account that was not confirmed yet, it emits `registration.completed.recording_studio_user` with `method: :otp`. A session that holds a signup source adds `source:` to that payload and then clears the session key. `otp.email_proof_completed.recording_studio_user` still fires. An already confirmed account does not emit `registration.completed`.

### Upgrade notes

- Bump to `0.39.0`. No Users migration.
- `after_registration` hooks now run for sibling-gem email-proof signups. A hook written as `->(user:, method:)` receives `method: :otp`. Declare `source:` to read a signup source. Pass `session:` into `complete_email_proof!` when that source should be on the event.
- Sign-in, session rotation, password confirmation, and `Directory#create_user!` are unchanged. A call without `session:` still emits `{ user_id:, method: :otp }` and does not read or clear a session.

## [0.38.0] - 2026-11-19

### Added

- Optional signup `source` for sibling gems. Pass it from server-side Ruby with `RecordingStudioUser.remember_signup_source!(request:, source:)` or `start_otp_challenge!(..., source:)`. When present, `registration.completed.recording_studio_user` includes `source:` for password confirmation, a new OAuth user, and OTP registration. `after_registration` passes `source:` only to hooks that declare that keyword.

### Upgrade notes

- Bump to `0.38.0`. No Users migration. Nothing is stored on the user or the one-time code row.
- Sign-in, session rotation, and registrations that do not pass a source keep the previous event payload `{ user_id:, method: }`.
- A hook written as `->(user:, method:)` keeps working. Declare `source: nil` to read the hash. A `source` query param or form field is ignored.
- A host that calls `complete_registration!` itself must pass `session:` so the stored source reaches the event.

### Changed

- Development and dummy Gemfiles pin the newest tags that resolve: Recording Studio `v7.3.0`, API `v1.2.1`, Accessible `v0.45.1`, Admin `v2.18.0`, Attachable `v0.31.0`, Cache `v0.7.0`, Icons `v0.4.0`, Logs `v0.8.0`, Metrics `v0.9.0`, Moveable `v6.0.0`, Trashable `v1.0.1`, and FlatPack `v0.1.377`. The dummy app also pins notifications `v0.19.1`, notifications email `v0.5.4`, notifications push `v0.10.0`, site settings `v0.6.0`, Terms and Conditions `v0.22.0`, Publishable `v1.1.0`, Root Switchable `v0.16.0`, OAuth `v0.25.0`, and MCP `v0.35.0`.

## [0.37.0] - 2026-11-18

### Added

- `config.after_auth_path` (default `nil`). A callable `->(controller:, user:) { path_or_nil }`. Password, OAuth, one-time code, and the sign-in link use it for sign-in and for finishing sign-up. A path is the redirect. `nil`, or a callable that returns `nil`, keeps the stored return path or the host root.

### Changed

- Successful sign-in and sign-up resolve that path in one method. A host sets `config.after_auth_path` in its initializer.

### Upgrade notes

- Bump to `0.37.0`. No Users migration.
- Set `config.after_auth_path` when sign-in or sign-up should land somewhere other than the stored return path or the host root. A Terms and Conditions host can return `RecordingStudioTermsAndConditions::Gate.after_auth_path(controller, user)`.

## [0.36.0] - 2026-11-18

### Added

- `config.signup_notice_partials` (default `[]`). Each entry is a partial path, the same style as `auth_body_start_partial`. Signup and other unsigned auth forms render that list next to the submit button. An empty list renders nothing.

### Removed

- Terms and Conditions coupling. Users no longer calls that gem, shows a terms checkbox, reads `accept_terms`, or prepends view paths. Consent copy belongs in `signup_notice_partials`. Acceptance belongs in `after_registration(user:, method:)`. The registration event is unchanged.

### Upgrade notes

- Bump to `0.36.0`. No Users migration.
- Set `config.signup_notice_partials` to the partials that should sit next to the submit button.
- Register `config.after_registration` to record acceptance. `method` is `:password`, `:oauth`, or `:otp`.

## [0.35.0] - 2026-11-17

### Added

- While email codes are paused, requesting a code emails one sign-in link instead of a code. The response matches the usual sent notice. The link stores only a digest, expires with `otp_expires_in`, and works once. Opening it shows a confirmation page and does not use the link. Signing in happens when that page is submitted, and that clears the code pause and the password pause. An invalid, expired, or used link shows the same page. It is not a guessable code, so the code pause does not apply to it. One link is sent per request, under the shared per-account send limit. The email is queued the same way as a code email.

### Changed

- A completed password reset clears the password pause, as does signing in with the link.
- A successful sign-in with a code, a password, or a link retires that user's unused sign-in links.
- Password sign-in runs a password digest compare for an unknown email, an OTP-only account, and an unconfirmed account, the same work as a real password check.
- The shared per-account send bucket uses `otp_resend_cooldown`.
- Email, IP, and session rate-limit keys are passed as those types.
- Boot raises outside development and test when `Rails.cache` is a memory store, a null store, or a file store. One-time codes raise only when codes are on. Password sign-in and reset limits use the same check whenever the store cannot share counts. Development and test log a warning.

### Upgrade notes

- Bump to `0.35.0`.
- Run `rails generate recording_studio_user:migrations` and migrate. That copies `create_recording_studio_user_sign_in_links`.
- Point `Rails.cache` at Redis or Memcached before boot in any deployed environment. A file store raises too. Development and test still warn.

## [0.34.0] - 2026-11-17

### Added

- Code sign-in pauses per account after `otp_lockout_max_failures` wrong codes (default 10) across registration, login, and confirmation challenges created inside `otp_lockout_window` (default 1 hour) and after the latest consumed challenge. The pause lasts `otp_lockout_duration` (default 1 hour). A correct code during the pause gets the same response as a wrong code. Requesting or resending a code returns the usual sent notice and does not issue or deliver one. A successful verify clears the count. One email is sent when a pause starts.
- Password sign-in pauses per account after `password_lockout_max_failures` wrong passwords (default 10) inside `password_lockout_window` (default 1 hour), for `password_lockout_duration` (default 1 hour). Failures are rows in `recording_studio_user_password_failures`. A correct password during the pause gets the same mismatch notice as a wrong password. A successful password sign-in clears the count. One email is sent when a pause starts. This does not enable Devise lockable. A code pause does not block password sign-in, and a password pause does not block codes.

### Changed

- Send and resend share one per-account email rate-limit bucket (one code per minute). IP and session keys keep their own scope. Resend's IP and session keys still use `otp_resend_cooldown`.
- When one-time codes are on and `Rails.cache` is a memory store or a null store, boot raises in production. Development and test still log a warning.

### Upgrade notes

- Bump to `0.34.0`.
- Run `rails generate recording_studio_user:migrations` and migrate. That copies `create_recording_studio_user_sign_in_lockouts`.
- Point `Rails.cache` at Redis or Memcached before production boot when one-time codes are on. A memory store or a null store raises.

## [0.33.0] - 2026-11-17

### Changed

- `users_update` passes `required_role: :edit`. Recording Studio API 1.8.0 raises at boot for a non-GET endpoint with `scope_id: false` that omits `required_role`. Update still calls `Access.authorize_edit!`. `users_show` stays GET with `scope_id: false` and does not pass `required_role`.

### Upgrade notes

- Bump to `0.33.0`. No Users migration.

## [0.32.0] - 2026-11-16

### Changed

- Require `recording_studio_api` `>= 1.1`, `< 2.0` and Recording Studio `>= 7.1`, `< 8.0`.
- Attachable is `>= 0.31.0`, `< 1`. That is the first release whose API constraint accepts 1.1.
- `users_show` and `users_update` pass `scope_id: false`. Those ids are user rows on the admin-only operations API, not recordings in a root. Show still calls `Access.authorize_view!`. Update still calls `Access.authorize_edit!`.
- Signup acceptance calls `pending_published_list(actor)` with no workspace root. Terms and Conditions 0.21 keeps those documents on the shared library. The dummy app registers `RecordingStudioTermsAndConditions::Library` and copies its libraries migration.
- Development and dummy Gemfiles pin the newest tags that resolve with API 1.1: Recording Studio `v7.3.0`, API `v1.1.0`, Accessible `v0.45.0`, Admin `v2.17.0`, Attachable `v0.31.0`, Cache `v0.7.0`, Icons `v0.4.0`, Logs `v0.8.0`, Metrics `v0.9.0`, Moveable `v5.0.0`, Trashable `v0.17.0`, and FlatPack `v0.1.377`. The dummy app also pins notifications `v0.19.1`, notifications email `v0.5.4`, notifications push `v0.9.1`, site settings `v0.6.0`, Terms and Conditions `v0.21.0`, Publishable `v1.1.0`, Root Switchable `v0.16.0`, OAuth `v0.24.0`, and MCP `v0.34.1`.

### Upgrade notes

- Bump to `0.32.0`. No Users migration.
- Install Recording Studio `7.1` or newer (below 8) and Recording Studio API `1.1` or newer (below 2).
- Moveable `v6.0.0` does not resolve: API 1.1 requires Moveable `>= 5.0`, `< 6.0`. Pin `v5.0.0`.
- Trashable `v1.0.0` does not resolve: Accessible, Admin, and OAuth cap Trashable below 1.0. Pin `v0.17.0`.

## [0.31.0] - 2026-11-16

### Changed

- Password sign-up does not confirm the account or sign the person in. It emails a one-time code and opens the existing code screen. The code confirms the account and signs them in.
- Password sign-in refuses an unconfirmed account. That screen can email a code instead.
- `password_registration_confirmation` is removed. Assigning it raises `ArgumentError`.
- `Directory.create_user!` takes `confirm:` and defaults to `false`. Staff create and connected-account create pass `confirm: true`.
- Password sign-up routes are drawn only when password registration is allowed. That is off when `primary_login_type` is `:otp`, and when `registration_authentication_methods` does not include `:password`.
- Password sign-up sets up email-code notifications and checks the code tables even when `otp_enabled` is false. A failed code send does not keep the account.
- The password sign-in code action is drawn only when a code screen is routed. When login codes are off, that action emails a confirmation code only for an account that still needs one. A confirmed account and an unknown address get the same notice and no login code.
- The confirmation-code email is queued after the signup transaction commits. A failure while saving the account still rolls the account back.

### Upgrade notes

- Bump to `0.31.0`. No new migration.
- Delete `config.password_registration_confirmation`. Password sign-up always confirms with an email code.
- Install the existing one-time-code tables if this host has not. Run `rails generate recording_studio_user:migrations` and migrate. Password sign-up sends the code through those tables and `recording_studio_notifications`, including when `otp_enabled` is false. A failed send rolls the new account back.
- Accounts that are already confirmed keep their passwords.
- An unconfirmed account can no longer sign in with a password. The password screen can email a confirmation code. When login codes are off, a confirmed account does not receive a login code from that button.
- A password saved before the inbox is proved stays only when the same browser that saved it enters the code. Any other confirmation clears that password and remembered sign-ins. A password set after a real confirmation stays.
- `RecordingStudioUser.create_user!` and `Directory.create_user!` no longer confirm. Pass `confirm: true` when staff or a connected account should confirm without a code.
- Hosts with `primary_login_type` `:otp`, or without `:password` in `registration_authentication_methods`, no longer have password sign-up routes.

## [0.30.0] - 2026-11-15

### Changed

- Require Recording Studio `>= 7.0`, `< 8.0`, Accessible `>= 0.43.1`, `< 1`, and Admin `>= 2.16.0`, `< 3`.
- `people_root` looks up the shared People root with `root_recording_for` and, when that returns nil, creates it with `create_root_recording!`. A concurrent insert that loses the unique index reads the root that won.
- Users metrics and the operations users API authorize with `RecordingStudioAccessible.admin?` on the root from `admin_root_resolver`. Admin `site_admin_recording_resolver` is not read.
- Development pins move to Recording Studio `v7.0.0`, Accessible `v0.43.1`, Admin `v2.16.0`, Trashable `v0.16.1`, and API `v0.23.4`. The dummy app also pins notifications email `v0.5.3`, notifications push `v0.8.4`, Terms and Conditions `v0.19.1`, Publishable `v0.18.0`, Root Switchable `v0.15.1`, OAuth `v0.21.9`, and MCP `v0.33.3`. API `0.23.4` filters kept recordings with `Recording.kept`. The dummy app copies the core events `root_recording_id` migration, drops `index_rs_publishable_child_per_parent`, and adds the core single-child index for Publishable.

### Upgrade notes

- Bump to `0.30.0`. No Users migration.
- Install Recording Studio 7, Accessible `0.43.1` or newer, and Admin `2.16.0` or newer. `root_recording_for` no longer creates a root. Host code that created a root by looking it up now calls `RecordingStudio.create_root_recording!`.
- `RecordingStudioUser.people_root` still returns the People root, creating it on first use. Pass `actor:` when the caller has one and `Current.actor` is empty. A second call returns the same root.
- Set `RecordingStudioAccessible.configuration.admin_root_resolver` to the kept admin root. Users metrics and the operations users API use that root. `RecordingStudioAdmin.configuration.site_admin_recording_resolver` is gone.

## [0.29.0] - 2026-11-13

### Added

- Password sign-in allows 5 requests per email and 10 per IP in 3 minutes. Password reset allows 3 per email and 10 per IP in 15 minutes. Both use `RecordingStudioCache::RateLimiter` on `Rails.cache`. The email key is the same HMAC of the normalized address as one-time codes. Each key is checked before any key is counted. Configure `password_sign_in_email_limit`, `password_sign_in_ip_limit`, `password_sign_in_period`, `password_reset_email_limit`, `password_reset_ip_limit`, and `password_reset_period`.
- `minimum_password_length` defaults to 12. `ProfiledUser` enforces it. The check does not read `Devise.password_length`.

### Changed

- A password sign-in over the limit shows `email_or_password_mismatch`, the same notice as an unknown email, a wrong password, or an OTP-only account.
- Password reset always shows Devise's send-instructions notice, for a known address, an unknown address, an OTP-only account, and a request over the limit. `Devise.paranoid` does not change it. The response does not say the address was not found. A request over the limit does not send another email.
- The dummy app sets Devise `password_length` to `12..128`. Seeded accounts use `Password123!`.

### Upgrade notes

- Bump to `0.29.0`. No Users migration.
- Point `Rails.cache` at Redis or Memcached. A memory store or a null store logs a warning at boot and cannot enforce these limits across processes.
- Passwords shorter than 12 characters no longer save. Set `config.minimum_password_length` to change that. Set the host Devise minimum to the same number.
- Password reset no longer switches to the paranoid notice when `Devise.paranoid` is true.

## [0.28.1] - 2026-11-12

### Fixed

- Inline one-time-code verify returns the fresh `csrf_param` and `csrf_token` after session rotation, in the JSON body and on `recording_studio_user:signed_in`. The inline script writes them to the page `csrf-param` and `csrf-token` meta tags when those tags exist. A foreign Origin is still 403, and no CORS header is added.
- A new address in the inline code box must tick the terms checkbox when Terms and Conditions has pending live terms for signup. The box reuses the signup continue-notice links. Unticked or missing, verify does not finish the account, sign the person in, or record acceptance. A ticked box records acceptance with source `checkbox`. An existing person signing in does not see the box. The full-page code step still shows the continue notice and records `continue_notice`.
- `return_to` keeps a query or fragment that contains `//`, `:`, or `@`, so a base64 token in the query is not dropped. The path is still checked for a scheme, a host, `//`, a backslash, `@`, whitespace, and control characters. The query and fragment still reject a backslash, control characters, whitespace, and unicode separators.

### Upgrade notes

- Bump to `0.28.1`. No Users migration.
- After an inline verify, use `csrf_token` from the JSON or the event on the next POST. The script updates the meta tags when they are on the page.
- Hosts that embed the inline box for a new address send `accept_terms=1` with the code when live terms are pending. The full-page code step is unchanged.
- Prefer a url-safe token in `return_to`. Path rules are unchanged. Query tokens may include `//`, `:`, and `@`.
- Pass `title:` to `OtpCodeForm` when the heading should sit in the box, and leave the modal title blank. Omit `title:` and the box stays without a heading. Resend still posts to the same action.

## [0.28.0] - 2026-11-12

### Added

- Sign-in, sign-up, one-time code, password reset, confirmation, and OAuth accept `return_to`. A safe relative path is kept with Devise `store_location_for(:user, ...)` so `after_sign_in_path_for` and `after_sign_up_path_for` send the person there.
- `RecordingStudioUser.auth_url_for`, `recording_studio_user_sign_in_path`, and `recording_studio_user_sign_up_path` build those entry URLs.
- `popup=1` renders a same-origin page after sign-in. The page posts `{ type: "recording_studio_user:signed_in" }` to the opener, then closes. The target origin is this host, or an origin in `config.popup_opener_origins`. If there is no opener, the window goes to `return_to`.
- Auth responses send `X-Frame-Options: DENY` and `Content-Security-Policy` `frame-ancestors 'none'`.
- `POST recording_studio_user_otp_start_path` and `RecordingStudioUser.start_otp_challenge!` send a one-time code for an email the caller already collected. The code page has the code field, a masked address, resend, and a link back to sign-in. A new address creates an account only when OTP registration is on. Signup terms still apply. The notice is the same whether or not the address exists.
- `render RecordingStudioUser::OtpCodeForm.new(masked_email:)` draws that same code box with no logo or page chrome, so a sibling gem can put it in its own modal. POST start, verify, and resend answer a Turbo frame or JSON when the request asks, and stay on the full page otherwise. A successful code signs the person in and returns the safe `return_to`, or dispatches `recording_studio_user:signed_in` for the caller to finish. These answers are same-origin only.

### Upgrade notes

- Bump to `0.28.0`. No Users migration. A request without `return_to` still lands on the previous default page.
- Put a signed, purpose-scoped token in your own return path. About 15 minutes is a good lifetime. On return, check that this person may do the action, then finish it with an idempotent POST. This gem does not call back into the caller.
- Auth screens are not frameable. An embed opens sign-in in a window with `popup=1` and reloads when it receives the message.
- To skip the email screen, POST `email` and `return_to` to `recording_studio_user_otp_start_path`, or call `RecordingStudioUser.start_otp_challenge!(request:, email:, return_to:)`. Do not send the email as a GET. OTP login, OTP registration, and signup terms stay on their existing flags.
- To keep the person in your own modal, render `RecordingStudioUser::OtpCodeForm` inside it. Send `Turbo-Frame: recording_studio_user_otp_inline` or `Accept: application/json` on the same three POSTs. A foreign `Origin` is rejected. No CORS headers are added.

## [0.27.3] - 2026-11-11

### Fixed

- Operations `users` index registers `page` and `per_page` on its
  `input_contract`, so API and MCP schemas expose the same offset paging
  the handler already uses. Extra query keys stay ignored.

### Upgrade notes

- Bump to `0.27.3`. No Users migration.
- List users MCP/OpenAPI now accept optional `page` and `per_page`. Extra
  query keys on that GET are ignored, as on `GET` without the contract.

## [0.27.2] - 2026-11-11

### Fixed

- Operations `users_create` without a password (OTP path) now records
  profile fields through `record_profile!`. `create_unconfirmed_user!`
  still takes `email` only. Create without names still leaves no Profile.

### Upgrade notes

- Bump to `0.27.2`. No Users migration.
- OTP admin create with `first_name` / `last_name` (and other profile
  keys) now persists them. Email-only OTP create is unchanged.

## [0.27.1] - 2026-11-04

### Fixed

- Password sign-in uses the same mismatch notice for an unknown email, a
  wrong password, and an OTP-only account. Timing still differs: bcrypt
  runs only for existing password accounts.
- Password reset uses the same Devise send-instructions notice (or the
  paranoid notice when `Devise.paranoid` is true) for unknown, password,
  and OTP-only addresses, and does not email a reset to OTP-only or unknown
  addresses.
- OmniAuth sign-in rotates the session before `sign_in`, matching password
  and OTP.

### Changed

- Password sign-up with an existing email uses the generic
  `signup_did_not_save` notice instead of confirming the address or that it
  is OTP-only. Sign-up still returns an error for an existing email. New
  accounts still sign in immediately, so HTTP status can still differ; a
  fully silent confirmable flow would be a larger redesign.
- Development pins: Accessible `v0.24.1`, Logs `v0.7.3`, Trashable
  `v0.12.2`, dummy Root Switchable `v0.11.4`. Recording Studio `v6.3.0`,
  FlatPack `v0.1.341`, and Metrics `v0.7.2` were already current. Admin,
  dummy Cache, dummy API, and `view_component` are unchanged.

### Upgrade notes

- Bump to `0.27.1`. No Users migration.
- Public i18n keys `otp_account_password`, `otp_account_reset`, and
  `email_taken` stay in the locale files unused. Password sign-in uses
  `email_or_password_mismatch`. Password reset uses
  `devise.passwords.send_instructions` (or `send_paranoid_instructions`
  when `Devise.paranoid` is true). Password sign-up with an existing
  email uses `signup_did_not_save`.
- This release does not add lockout or rate limiting for password sign-in.

## [0.27.0] - 2026-11-04

### Fixed

- Auth Default Layout titles and subtitles escape apostrophes once (`We'll`, not a visible `We&#39;ll`).

### Changed

- Signed-out auth screens use core `recording_studio/default_layout` through
  `recording_studio_layout { RecordingStudioUser.configuration.layout }`.
  Confirmations and passwords include `RecordingStudio::ControllerLayout`
  because they inherit from Devise. The gem no longer ships
  `layouts/recording_studio_user/auth`. `auth/_shell` is an in-page content
  wrapper (centered `max-w-sm` column, logo above the heading). First screens
  skip Default Layout page nav.

### Upgrade notes

- Bump to `0.27.0`. No Users migration.
- Drop a host copy of `layouts/recording_studio_user/auth.html.erb` if you
  only kept it for viewport centering. Keep or restore `auth/_shell` only as
  page content, not as a layout. Override `config.layout` (Users or core)
  when the host layout should differ. `auth_body_start_partial` now
  renders at the start of the page body, not before `<main>` on a custom
  `<body>`.

## [0.26.6] - 2026-11-04

### Changed

- Public gemspec change. `recording_studio_cache` widens from `~> 0.5`
  to `>= 0.5, < 1`. Hosts can now resolve Cache 0.6.x, which needs core
  6.1+. Development pins Recording Studio `v6.3.0`, FlatPack `v0.1.341`,
  Accessible `v0.24.0`, root Cache `v0.6.2`, Logs `v0.7.2`, and Metrics
  `v0.7.2`. Admin stays on `v2.7.0`. Dummy stays on Cache `v0.5.1` and
  Site Settings `v0.2.1`. Dummy long-tail tags that still resolve:
  Notifications `v0.14.7`, Notifications Email `v0.5.1`, Terms and
  Conditions `v0.14.2`, Publishable `v0.13.0`, Root Switchable `v0.11.3`,
  API `v0.17.1`, Oauth `v0.21.0`, MCP `v0.23.2`. API `v0.18.1` stays off
  because Oauth and MCP still cap API below 0.18. Dummy copies the
  Notifications inbox and email suppression migrations, and sets Root
  Switchable `layout` to `"recording_studio/default_layout"`. Lockfiles
  bump rack to 3.2.8 and dummy addressable to 2.9.2. Transitive lockfile
  bumps also include view_component 4.22.0, nokogiri 1.19.7, loofah
  2.25.3, rails-html-sanitizer 1.7.2, and io-console 0.9.5.

### Upgrade notes

- Bump to `0.26.6`. No Users migration. This is a public gemspec change.
  Hosts matching `recording_studio_cache ~> 0.5` can now resolve Cache
  0.6.x, which needs Recording Studio 6.1+. Keep Admin at `v2.7.0` unless
  you bump it separately. Dummy still pins Cache `v0.5.1` because Oauth
  and Root Switchable gemspecs cap Cache at `~> 0.5`.

## [0.26.5] - 2026-10-29

### Changed

- Refresh development pins only. The root Gemfile now pins Recording Studio
  `v6.3.0` and Cache `v0.6.0`. Dummy stays on core `v6.1.0` and Cache
  `v0.5.1`. FlatPack stays on `v0.1.329`. The public
  `recording_studio_cache` requirement is unchanged (`~> 0.5`).

### Upgrade notes

- Bump to `0.26.5`. No Users migration. This release only refreshes
  development pins. Hosts already matching `recording_studio_cache ~> 0.5`
  do not need a Cache bump from this gemspec.

## [0.26.4] - 2026-10-28

### Changed

- Development pins FlatPack `v0.1.329`. The gemspec still requires
  `flat_pack` >= 0.1.328. Button `icon:` still accepts a trusted `<svg`
  string. Users does not prepend Button.

### Upgrade notes

- Bump to `0.26.4`. No Users migration. Hosts must stay on FlatPack >=
  0.1.328. Dummy and development Gemfiles pin tag `v0.1.329`. Continue-with
  provider buttons still pass inline SVG to `FlatPack::Button` `icon:`.

## [0.26.3] - 2026-10-28

### Removed

- Drop the Users `FlatPack::Button` `icon:` SVG prepend. FlatPack 0.1.328
  (`d1206e7c515bff9c25c01a2f5c6399d208ba667e`) paints trusted inline SVG
  `icon:` strings the same way `List::Item` does.

### Changed

- Require `flat_pack` >= 0.1.328. Development pins that merge commit.

### Upgrade notes

- Bump to `0.26.3`. No Users migration. Hosts must be on FlatPack >=
  0.1.328. Continue-with provider buttons still pass inline SVG to
  `FlatPack::Button` `icon:`.

## [0.26.2] - 2026-10-28

### Changed

- Draw engine routes and boot helpers in smaller units so RuboCop metrics
  apply. No `rubocop:disable` on those files. `Engine.apply_profiled_user!`,
  `Engine.apply_otp_setup!`, and `Engine.load_user_class` remain as thin
  delegators onto `EngineBoot`.
- `replace_profile_image!` now authorizes Attachable `:upload` when it
  issues a replacement blob (`ProfileImage::Blobs`). Previously that blob
  was prepared without that check. Edit Profile does not duplicate the
  check. `create_user!` still bootstraps `:admin` on the owner's Profile,
  which includes upload. An actor without an access row on that Profile
  is forbidden.
- Auth, profile, and sign-in method copy uses Flatpack `PageTitle`,
  `Content`, and `SectionTitle` instead of raw `<p>` tags. The OTP code
  page still uses large monospace, select-all text for the code.

### Upgrade notes

- Bump to `0.26.2`. No Users migration. Hosts that already run Users 0.26.1
  need no code changes. Profile image replace now requires Accessible
  access that Attachable treats as upload (normally `:edit`).

## [0.26.1] - 2026-10-27

### Removed

- Drop leftover gem-template install files from the packaged gem
  (`lib/generators/gem_template/` and the example
  `db/migrate/20250101000001_create_gem_template_pages.rb`). They were never
  part of Users install.
- Remove `bin/rename_gem`, `test/rename_verification_test.rb`, and the
  rename rake tasks (including `rake test:rename_verification`).

### Upgrade notes

- Bump to `0.26.1`. No Users migration. Hosts that already run Users 0.26.0
  need no code changes.

## [0.26.0] - 2026-10-27

### Changed

- Require `recording_studio` >= 6.1.0 and `flat_pack` >= 0.1.320. Development
  pins Recording Studio `v6.1.0` and FlatPack `0.1.324`
  (`d005941bf5a09a51582d5b7418fe5486738474eb`).
- Require `view_component` >= 4.14, < 5.
- `config.layout` defaults to `nil`. Assignments go through
  `RecordingStudio::Layout.accept`. Signed-in controllers use
  `recording_studio_layout`. Sign-in, sign-up, and password screens stay on
  `recording_studio_user/auth`.
- Profile, OTP code, and sign-in method screens set `content_for :title`
  (and `:subtitle` where the page has one). Left chrome uses
  `flat_pack_page_nav`. Right actions use `register_page_nav`. Cards use
  `shadow: :md`.
- Development pins Admin `v2.7.0` and Attachable `v0.22.0`. Attachable no
  longer ships Library or Placement recordables. Drop those names from
  `config.recordable_types`.
- `replace_profile_image!` signs the replacement blob with
  `RecordingStudioAttachable::DirectUpload::PURPOSE` (`:attachable_upload`).
- Edit Profile uses `FlatPack::ImageInput::Component` (`shape: :circle`,
  `size: :"2xl"`) with Attachable's revision-upload controller. Choosing a
  file direct-uploads to the profile recording. **Update profile** calls
  `assign_profile_image!`. The clear control calls `remove_profile_image!`
  when a photo is already saved. The submit row has `pt-4`.

### Upgrade notes

- Bump to `0.26.0`. No Users migration.
- Remove `include RecordingStudio::UsesDefaultLayout` and any
  `layout "recording_studio/default_layout"` on host controllers that should
  follow the core layout. Set `RecordingStudioUser.configuration.layout` to
  `nil`, a layout name, `false`, or `->(controller:) { ... }`.
- Replace `recording_studio_page_nav` and inline page titles on overrides of
  these screens with `content_for :title`, `flat_pack_page_nav`, and
  `register_page_nav`. Load FlatPack stylesheets before Tailwind.
- Remove `RecordingStudioAttachable::Library` and
  `RecordingStudioAttachable::Placement` from `recordable_types` when you
  move to Attachable 0.22.
- Sibling engines that still call `RecordingStudio::UsesDefaultLayout` need
  a host shim until those gems drop the concern. Site Settings `v0.2.1` and
  OAuth `v0.17.0` are in that set. Admin `2.7.0` renamed `engine_layout` to
  `layout`.
- Hosts that post a `signed_blob_id` to Attachable sign it with purpose
  `:attachable_upload`. `replace_profile_image!` does that.
- Edit Profile no longer renders `render_attachment_file_button`. Overrides
  of that screen should use `FlatPack::ImageInput::Component` and post
  `profile_image[signed_blob_id]` (or `profile_image[remove]=1`) with the
  profile form. FlatPack must be >= 0.1.320.

## [0.25.2] - 2026-10-22

### Changed

- Runtime dependency `recording_studio_metrics >= 0.3, < 1.0` (CI tested with
  `0.5.0`). No code change.

### Upgrade notes

- Bump to `0.25.2`. No migration. No code change. The Metrics ceiling is now
  `< 1.0`.

## [0.25.1] - 2026-10-21

### Added

- `config.auth_body_start_partial` (default `nil`). When set, the auth layout
  renders that host partial at the start of `<body>` on every unsigned auth
  page, unless a view already filled
  `:recording_studio_user_auth_body_start` with `content_for`.

### Upgrade notes

- Bump to `0.25.1`. No migration. Leave the option unset and auth HTML stays
  as in `0.25.0`. To inject the same markup on sign in, sign up, and the other
  auth screens without copying the layout or overriding `auth_site_logo`:

```ruby
config.auth_body_start_partial = "shared/views_tracking"
```

- A filled `content_for :recording_studio_user_auth_body_start` still wins, so
  the partial is not rendered twice.

## [0.25.0] - 2026-10-21

### Added

- Auth layout `layouts/recording_studio_user/auth` yields
  `:recording_studio_user_auth_body_start` at the top of `<body>`. Hosts can
  inject markup there without copying the layout.

### Changed

- `.ruby-version` (root and dummy) is `3.3.12` so GitHub `ubuntu-latest`
  (`ubuntu-26.04`) can still install Ruby for lint and security jobs.

### Upgrade notes

- Bump to `0.25.0`. No migration. Unused, the slot is empty and the auth HTML
  is unchanged. To inject at the start of the auth body from a view that layout
  wraps (sign-in, for example):

```erb
<% content_for :recording_studio_user_auth_body_start do %>
  <%= recording_studio_track_views %>
<% end %>
```

- Do not copy `app/views/layouts/recording_studio_user/auth.html.erb` only to
  add that markup. The helper in the example is a host helper (for example from
  RecordingStudio_views). This gem does not depend on it.

## [0.24.1] - 2026-10-20

### Changed

- Runtime dependency `recording_studio_metrics` is now `>= 0.3, < 0.6`. The
  development Gemfile pins GitHub tag `v0.5.0`. Dummy stays on `v0.3.1` because
  MCP `v0.17.0` still requires Metrics `< 0.4`.

### Upgrade notes

- Bump to `0.24.1`. No migration. Pin Metrics `v0.5.0` when every other
  Recording Studio gem in the bundle allows Metrics `< 0.6`. Hosts may stay on
  Metrics `0.3.x`. Dummy MCP `v0.17.0` cannot take Metrics `0.5.0` yet.

## [0.24.0] - 2026-10-16

### Added

- `RecordingStudioUser.request_otp!(email:, purpose:, request:, session:)` asks for a registration or login code. It normalizes the email, reserves the rate limit, finds or creates the unconfirmed user, then issues. Login does not create a user. A throttled request creates nothing.
- Open OTP challenges have a partial unique index on `(user_id, purpose)` where the row is not consumed and not revoked (`index_rs_user_otp_challenges_open_purpose`).

### Changed

- `request_otp!` and `resend_otp!` return `IssueOtp::Result` with `status` `:issued`, `:throttled`, or `:suppressed`. They do not raise `RateLimited`.
- Unknown, existing, disabled, and password-registered addresses get the same check-email response. Disabled addresses are skipped and no code is sent. OTP registration no longer redirects to sign-in with "email already taken".
- The email rate-limit bucket is an HMAC-SHA256 of the normalized address. The HMAC key is derived from `secret_key_base`. Email, IP, and session are checked for a block before any of them is consumed.
- `create_unconfirmed_user!` rescues `ActiveRecord::RecordNotUnique` and returns the existing row.
- `resend_otp!` uses that same email digest.

### Upgrade notes

- Bump to `0.24.0`. Replace `issue_otp!` with `request_otp!`. Check `result.throttled?` instead of rescuing `RecordingStudioUser::RateLimited` around a code request.
- Run `bin/rails generate recording_studio_user:migrations` and migrate. Hosts that already created `recording_studio_user_otp_challenges` pick up `add_open_otp_challenge_index`.
- Add a case-insensitive unique index on `users.email` if the host does not have one yet. A unique index on `LOWER(email)` is the usual shape.
- Point `Rails.cache` at a shared, atomic store (Redis or Memcached) before enabling one-time codes. A memory store or a null store logs a warning at boot and cannot enforce these limits across processes.

## [0.23.3] - 2026-10-16

### Fixed

- `users_create` and `users_update` set `reject_unknown: true` on their `input_contract`. Extra keys return `422` with `Unknown parameters` naming the field. OpenAPI and MCP 0.17 set `additionalProperties` false on those tool schemas. Allowlisted profile keys (including top-level extras such as `locale`) still write. `PATCH` with `email` still returns `422` `email cannot be changed through the operations users API`.

### Upgrade notes

- Bump to `0.23.3`. No gemspec dependency change and no migration. Hosts or MCP clients that sent extra keys on create or update now get `422` instead of those keys being dropped. Pin MCP `v0.17.0` to pick up `additionalProperties: false` on the tools.

## [0.23.2] - 2026-10-16

### Fixed

- `PATCH` users (`users_update`) touches the Devise user after `record_profile!`, so serialized `updated_at` moves.

### Changed

- `users_create` and `users_update` pass `input_contract` to `RecordingStudioApi.register_endpoint`. OpenAPI and MCP 0.17 list the real writable fields (`email`, `password`, `password_confirmation`, profile keys, and allowlisted extras such as `locale`). `reject_unknown` is `false`, so extra keys still reach the handler. Update does not declare `email` or `password`.

### Upgrade notes

- Bump to `0.23.2`. No gemspec dependency change and no migration. Hosts already on API 0.11 and MCP 0.17 pick up the tool fields after this gem bump. No change is required in RecordingStudio_api or RecordingStudio_mcp.

## [0.23.1] - 2026-10-16

### Changed

- Docs name the MCP 0.17 tools for the existing users metrics. An operations
  client that passes `RecordingStudioUser::Api::Access.can_view?` sees
  `users-total`, `users-signups`, `users-total_over_time`, `users-by_method`,
  and `users-confirmation`. `users-signups` and `users-total_over_time` accept
  `from`, `to`, and `interval`. The other three accept none of those. None of
  the five accept `group_by` or `filters`. The gem does not register the tools.
  `RecordingStudioMcp::CatalogMetricTools.execute` of `users-total` for a client
  that fails the check raises `RecordingStudioApi::AuthorizationError`.

### Upgrade notes

- Bump to `0.23.1`. No gemspec dependency change and no migration. Hosts that
  want the tools install MCP `v0.17.0` with Metrics `>= 0.3.0` and `< 0.4`.

## [0.23.0] - 2026-10-14

### Added

- `otp_challenges.failed_over_time` metric on a new `:otp_challenges` resource
  (`RecordingStudioUser::OtpChallenge`, `blast_radius: :site`, AdminRoot
  `:view` via `RecordingStudioUser::Api::Access.can_view?`, exposed on
  `:operations`). It counts OTP challenges that `VerifyOtp` locked after
  `otp_max_attempts` wrong codes, bucketed by `revoked_at`. Challenges revoked
  because a new code was issued, expired-unused challenges, and wrong codes
  that did not lock a challenge are not counted. Unit `count`. Takes `from`,
  `to` and `interval`, and `group_by: purpose` (groups under 5 fold into
  `other`). No filters, because no OTP list endpoint exists.

### Changed

- `users.confirmation` now sets `unit: "count"`.
- Requires `recording_studio_metrics` `~> 0.3` (git tag `v0.3.1`, for
  `group_by` and `min_group_size`). Hosts pinning Metrics `v0.2.3` must move
  to `v0.3.1`. Bump to `0.23.0`.

## [0.22.0] - 2026-10-14

Breaking: the `user_count` Operations API endpoint is removed. User counts
belong in Metrics.

### Removed

- `GET users/count` on the `:operations` API (`user_count` endpoint, and so the
  `user_count` MCP tool), `RecordingStudioUser::Api::UserCount`, and the
  `USER_COUNT_ENDPOINT` / `USER_COUNT_PATH` constants. Read the `users.total`
  metric instead (`users.total_over_time` for history).

### Changed

- `RecordingStudioUser::Api::USER_COUNT_API` is renamed `USERS_API` (still
  `:operations`). Bump to `0.22.0`.
- Removed the engine `recording_studio_user.i18n` initializer that appended
  `config/locales` onto `I18n.load_path`. Rails still loads the engine English
  file through the engine `config/locales` path.

### Added

- Dummy boot-order host override
  `test/dummy/config/locales/recording_studio_users_boot_override.en.yml` for the
  rarely shown `recording_studio_user.omniauth.not_connected` flash, with a
  real-page render assert. Probe keys stay under `test/dummy` (not packaged).

## [0.21.0] - 2026-10-13

OTP cooldown uses the shared `RecordingStudioCache::RateLimiter`.

### Changed
- `Services::OtpRateLimiter` is a thin adapter over
  `RecordingStudioCache::RateLimiter` (`backend: :rails_cache`, `strategy: :ttl`,
  `limit: 1`, `store: Rails.cache`, `fail_closed: true`). Public
  `allow_request!(scope:, key:)`, `cooldown_for`, `RateLimited`, and
  `otp_resend_cooldown` are unchanged.
- Cache storage keys move from `recording_studio_user:otp:#{scope}:#{key}`
  (boolean `true`) to `recording_studio_user:otp:rl:#{scope}:#{key}` (integer
  counter). Incrementing a legacy boolean raises `NoMethodError`; the new key
  avoids that. Legacy boolean keys follow the host cooldown
  (`otp_resend_cooldown`, or one minute for `:issue`); a `nil` cooldown never
  expires. Happy-path keys still use a TTL (main already set `expires_in:` on
  write; the shared limiter keeps a TTL via `strategy: :ttl`).
- Runtime dependency `recording_studio_cache` `~> 0.5` (GitHub tag `v0.5.0`).

### Upgrade notes
- Bump to `0.21.0` and pin `recording_studio_cache` at tag `v0.5.0`. No migration.
- OTP rate-limit bucket identity (scope + email / IP / session) and cooldown
  lengths are the same. During a rolling deploy, a host may briefly allow one
  extra request per bucket while a legacy boolean key still exists alongside the
  new counter key; both expire according to their own TTL (or never, for `nil`).
- Store is still `Rails.cache` only (main never had a configurable
  `cache` / `cache_store` on Users). There is still no limit config: main was a
  one-shot cooldown, so the adapter always passes `limit: 1` and never uses the
  shared limiter’s `limit <= 0` “disabled” path.
- Odd `cooldown_for` values (normally blocked by `otp_resend_cooldown`’s
  positive check) keep main’s `expires_in:` behavior: `0` always allows;
  `nil` sticky-blocks after the first allow; non-Numeric (e.g. `"60"`) raise
  from `expires_in:`. Negative `expires_in:` raises only when
  `ActiveSupport::Cache::Store.raise_on_invalid_cache_expiration_time` is true;
  otherwise the invalid expiry is reported and the write proceeds without an
  expiry (same as main).
- `fail_closed: true` only turns a rescued connection/IO/timeout from a custom
  store’s increment/write into `RateLimited`. The boolean pre-read and the
  0/nil/negative/string-period `expires_in:` path still propagate or allow as on
  main. Stock Redis/MemCache stores still allow during an outage (their failsafe
  does not raise into that rescue).

## [0.20.0] - 2026-10-13

Hosts can register after-registration callbacks that run on successful sign-up.

### Added
- `config.after_registration` accepts a callable or a class-name string whose
  constant responds to `.call(user:, method:)`. Multiple registrations are
  allowed and run in order.
- Hooks fire from `RegistrationCompleted.emit!` in the same
  `after_all_transactions_commit` callback as
  `registration.completed.recording_studio_user`, for password, OAuth
  (new users only), and OTP sign-ups. They do not fire on login or identity
  linking.
- A hook error is logged and reported with `Rails.error.report` (`handled: true`)
  and does not break sign-up or other hooks. The instrumentation event name and
  payload are unchanged so RecordingStudio_onboarding subscribers keep working.

### Upgrade notes
- Bump to `0.20.0`. No migration.
- Optional: register `config.after_registration` in the Users initializer when
  the host needs work on sign-up beyond the existing ActiveSupport::Notifications
  event. Prefer this over inventing a parallel subscriber when the host owns the
  callback.

## [0.19.0] - 2026-10-09

Users can be listed, shown, created, and updated on the host's named `:operations` API.

### Added
- Operations endpoints when `recording_studio_api` is present (still no gemspec dependency):
  `GET users`, `GET users/:id`, `POST users`, and `PATCH users/:id` on `:operations` only.
  There is no `DELETE`, and nothing new is registered on the public API.
  `GET users/count` stays the existing endpoint.
- List is offset-paged (`page`, `per_page`, default 50, max 100) in `created_at desc`
  order, the same order as the Admin users screen. No `?q=` search.
- Show, create, and update return id, email, first and last name, time zone,
  confirmed_at, created_at, updated_at, registered_with, linked identity provider
  names, and allowlisted additional profile attributes. Password digests, tokens,
  and OTP secrets are never returned.
- `POST` with a password calls `RecordingStudioUser.create_user!`, which records a
  People-root Profile. Omit the password when one-time codes are enabled and `POST`
  calls `create_unconfirmed_user!`: an unconfirmed `registered_with: otp` account,
  no profile, and no Terms acceptance. Omit the password when one-time codes are
  off and `POST` returns `422` with `password is required`. Admin create does not
  emit `registration.completed.recording_studio_user`.
- `PATCH` updates profile fields through `record_profile!`. A request that includes
  `email` returns `422`.
- List and show require Accessible `:view` on AdminRoot. Create and update require
  `:edit` on AdminRoot. The API client is the Accessible actor.

### Upgrade notes
- Bump to `0.19.0`. No migration in this gem. Dummy loads Recording Studio API tables
  for the host demo.
- `create_user!` still requires a password. Create without a password calls the
  existing `create_unconfirmed_user!` only when `otp_enabled?` is true, and does
  not confirm the account.
- Hosts that already name `:operations` get the user routes when `recording_studio_api`
  is loaded. Add that gem in the host Gemfile. Dummy pins `v0.6.7`.
- Grant the operations API client Accessible `:view` (list and show) or `:edit`
  (create and update) on AdminRoot.
- Public API clients cannot list or change users.
- RecordingStudio_api **v0.6.7** (or newer) matches registered endpoints by path and
  HTTP verb. Pin that tag so `POST users` and `PATCH users/:id` dispatch correctly.

## [0.18.3] - 2026-10-09

Site-wide user metrics authorization uses the site admin resolver and denies access when that resolver raises.

### Fixed
- `RecordingStudioUser::Api::Access` resolves the admin root with
  `site_admin_recording_resolver`, then `access_recording_resolver`.
  Metrics `can_view?` still checks AdminRoot `:view` through Accessible.
  A resolver error (for example a controller-bound resolver called with no
  controller) denies the check instead of failing metrics discovery.

### Upgrade notes
- Bump to `0.18.3`. No migration.
- Hosts that set `site_admin_recording_resolver` now use that recording for
  users metrics authorization. Hosts that only set `access_recording_resolver`
  keep that recording. A raising resolver now denies access instead of
  returning 500 from discovery.

## [0.18.0] - 2026-10-09

OTP screens are not routed when OTP (or registration / login OTP) is off.

### Changed
- `recording_studio_user_auth_for` and the engine auth draw omit OTP paths
  (`sign_up/otp`, `sign_up/verify`, `sign_up/resend`, `sign_in/otp`,
  `sign_in/verify`, `sign_in/resend`, and engine `otp_codes`) unless
  `otp_enabled` and the matching `otp_registration_enabled` /
  `otp_login_enabled` flag are on. Host initializers already run before
  routes draw (same rule as `mount_path`), so a host with OTP opt-in and
  off gets a normal missing route instead of a controller
  `RoutingError` error page. Password email screens are unchanged.
  Controller guards remain as a safety net when routes were drawn with
  OTP on and a flag is later flipped without a reload.

### Upgrade notes
- Bump to `0.18.0`. No migration.
- Keep OTP flags in the host initializer before routes are evaluated.
  After changing OTP flags in development, reload routes (or restart)
  so the draw matches config.
- No change for hosts that already run with OTP fully enabled.

## [0.17.0] - 2026-10-09

Site-wide user metrics register with Recording Studio Metrics for the operations API.

### Added
- `RecordingStudioUser::Metrics.register!` registers a `:users` resource
  (`blast_radius: :site`) with RecordingStudioMetrics. Metrics:
  `users.total` (Total users), `users.signups` (Signups over time),
  `users.total_over_time` (Total users over time,
  `semantics: "population_at_end_of_period"`), `users.by_method` (Signups by
  method on `registered_with`), and `users.confirmation` (Confirmed vs
  unconfirmed) when `confirmed_at` exists. Each is exposed on `:operations`
  only. `api_authorize` uses `RecordingStudioUser::Api::Access.can_view?`
  (AdminRoot `:view`).
- Runtime dependency `recording_studio_metrics` `~> 0.2` (GitHub tag `v0.2.0`).

### Upgrade notes
- Bump to `0.17.0`. No migration.
- Add `recording_studio_metrics` at tag `v0.2.0`.
- This gem does not call `RecordingStudioMetrics::Api.register!`. The host
  registers Metrics endpoints once:

```ruby
RecordingStudioMetrics::Api.register!(api: :operations)
```

## [0.16.0] - 2026-10-08

Host `app/views` overrides win over this gem’s auth screens again.

### Changed
- Signup view path preference is host → Users → TnC/Devise. The previous
  `prepend_view_path` of the gem’s views put Users ahead of the host, so a
  host copy at `app/views/recording_studio_user/auth/registrations/...` never
  rendered. Auth `BaseController` (and the engine-wide signup path helper)
  still put Users ahead of TnC’s `extra_fields` override and Devise’s
  defaults; they then put the host `app/views` in front.
  `ApplicationController` also prefers the host path on Users controllers.

### Upgrade notes
- Bump to `0.16.0`. No migration.
- No change for hosts that do not override gem views.
- To customize a screen, add the template under the host `app/views` with the
  same path as the gem (for example
  `app/views/recording_studio_user/auth/registrations/new.html.erb`).

## [0.15.0] - 2026-10-08

Hosts can subscribe to one registration-completed event for password, OAuth, and
OTP sign-up.

### Added
- `registration.completed.recording_studio_user` ActiveSupport::Notifications
  event with payload `{ user_id:, method: }` where `method` is `:password`,
  `:oauth`, or `:otp`. Emitted only after commit, and only for new accounts
  (not login, and not OAuth identity linking).
- OTP registration still emits
  `otp.registration_completed.recording_studio_user` unchanged, and also emits
  the unified event with `method: :otp`.

### Upgrade notes
- Bump to `0.15.0`. No migration.
- Subscribe to `registration.completed.recording_studio_user` when you want one
  hook for every successful registration path. Keep listening to
  `otp.registration_completed.recording_studio_user` if you already depend on
  it; that event is unchanged.

## [0.14.0] - 2026-10-07

The gem ships English default copy only. Other languages belong to the host.

### Changed
- Engine `config/locales/` contains only `en.yml` under `recording_studio_user.*`.
  French copy moves to the dummy app (`test/dummy/config/locales/fr.yml`) so
  dummy can still switch locale.
- Edit Profile Language select lists `I18n.available_locales` (or Recording
  Studio Internationalization when that gem is loaded). It no longer always
  offers English, Français, and 日本語.

### Upgrade notes
- Bump to `0.14.0`. No migration.
- If you relied on bundled French, copy the `recording_studio_user.*` keys into
  `config/locales/fr.yml` (dummy's file is a complete starting point) and list
  `:fr` in `config.i18n.available_locales`. Without a host file, French screens
  fall back to the English defaults.
- Language select follows the host locale list. Set
  `config.i18n.available_locales` to the languages you offer. Install
  Recording Studio Internationalization if you want that gem to own the list
  and names.
- Override any `recording_studio_user.*` key in the host locale files; host
  translations win. Leave `config.login_title` unset to follow I18n.

## [0.13.0] - 2026-10-07

A signed-in profile can store a preferred language so Recording Studio
Internationalization can read and write it. Gem screens, flashes, and OTP copy
now ship in English and French.

### Added
- `:locale` is on `additional_profile_attributes` by default. The value lives
  in the existing Profile jsonb extras under `"locale"`. No new column.
- Edit Profile shows a Language select (English, Français, 日本語, plus
  `Default English` when the site default is English). When Recording Studio
  Internationalization is loaded, the select uses that gem's available locales
  and default instead.
- My Profile shows the chosen language when one is saved.
- Blank language unsets the key so Internationalization can fall back.
- Gem-owned locale files `config/locales/en.yml` and `config/locales/fr.yml`
  under `recording_studio_user.*`. The engine adds them to the host load path.

### Changed
- `record_profile!` keeps existing extras when `additional_profile_attributes`
  is omitted, and merges submitted extras on top of the current hash. Blank
  `"locale"` is dropped rather than stored as an empty string.
- The install generator no longer assigns `additional_profile_attributes = []`,
  which would have wiped the default `:locale` allowlist.
- Auth, profile, OTP, OmniAuth, and helper copy resolve through I18n at call
  time. `config.login_title` still wins when the host sets it; the default
  follows the current locale (`Welcome back` / `Heureux de vous revoir`).
- Saving a Language on Edit Profile translates the “Profile updated.” flash in
  that locale (`Profil enregistré.` for French). Dummy prefers the submitted
  or saved profile locale over a leftover `?locale=` cookie.

### Upgrade notes
- Bump to `0.13.0`. No migration.
- New installs get `:locale` on the allowlist. If your initializer sets
  `config.additional_profile_attributes = []`, remove that assignment or
  `config.additional_profile_attributes |= [:locale]` so Internationalization
  can persist a signed-in preference.
- Adding other extras: `config.additional_profile_attributes |= [:nickname]`
  so you do not drop locale.
- Language is a free string in jsonb. Internationalization still checks the
  host's available locales when it writes from its language selector.
- Hosts get English and French for Users screens automatically. Add another
  language by supplying the same `recording_studio_user.*` keys (for example
  `config/locales/ja.yml`) and adding that locale to `config.i18n.available_locales`.
- If you still assign `config.login_title = "Welcome back"`, that string will
  not switch language. Leave it unset to follow I18n.

## [0.12.8] - 2026-10-07

Ops API endpoint `user_count` on `:operations` (PR #37).

### Added
- Soft Recording Studio API registration for `user_count` on the named
  `:operations` API (`GET users/count`). The handler returns
  `{ count: RecordingStudioUser.config.user_class.count }`, the same source as
  the admin Total users widget. Registration runs only when
  `RecordingStudioApi.respond_to?(:register_endpoint)`. This gem does not
  depend on `recording_studio_api` and does not define `config.api :operations`.

### Upgrade notes
- Bump to `0.12.8`. Hosts that mount the named `:operations` API get
  `GET users/count` when `recording_studio_api` is present.

## [0.12.7] - 2026-10-06

Requiring OmniAuth no longer loads deprecated `ActiveSupport::Configurable`.

### Changed
- `omniauth-rails_csrf_protection` moves from `~> 1.0` to `~> 2.0`. Version
  `1.0.2` included `ActiveSupport::Configurable` on its token verifier, which
  Rails 8.1 deprecates and Rails 8.2 removes. The warning pointed at
  `lib/recording_studio_user/omniauth.rb` because that file used to require
  the gem at load time. 2.x keeps the same middleware. On Rails 8.1+ it
  delegates CSRF config to `ActionController::Base.config` instead of
  including Configurable. Users requires the gem after initialize so other
  engines can register helpers before that load. CSRF request validation
  still uses TokenVerifier. Host OmniAuth config (`config.omniauth_providers`,
  credentials, callbacks) is unchanged.
- Development and dummy Gemfiles pin RecordingStudioAccessible `v0.11.1`,
  RecordingStudioAdmin `v2.0.4`, and RecordingStudioAttachable `v0.7.1`. Dummy
  also pins RecordingStudioRootSwitchable `v0.5.3`. `recording_studio` stays on
  git tag `v4.2.2`.
- Gemspec Accessible constraint widens from `~> 0.8` to `~> 0.11`. Attachable
  widens from `~> 0.5.0` to `~> 0.7`. Admin stays `~> 2.0`.
- Dummy copies Accessible 0.8–0.11 migrations (`depends_on_recording_id` was
  already present; access invitations and string `role` are new) plus Attachable
  0.6–0.7 columns (`root_recording_id`, caption/credit/alt_text). Seeds and
  tests already grant through `bootstrap_owner_access!` and `grant_access`.

### Upgrade notes
- Bump to `0.12.7`. Bundler resolves `omniauth-rails_csrf_protection` 2.x with
  this gem. Do not pin the CSRF gem to 1.x. No host OmniAuth initializer change.
- Use Accessible `0.11.x` (tag `v0.11.1`), Admin tag `v2.0.4`, and Attachable
  `0.7.x` (tag `v0.7.1`) with this development pin set.
- Hosts upgrading Accessible should run
  `bin/rails generate recording_studio_accessible:migrations` then
  `bin/rails db:migrate` so `recording_studio_accesses.role` is a string and the
  invitations table exists. Grant through Accessible public services;
  `RecordingStudio::Access` is readonly.
- Hosts upgrading Attachable should run
  `bin/rails generate recording_studio_attachable:migrations` then migrate.
- Development and dummy Gemfiles pin `recording_studio` to git tag `v4.2.2`
  (commit `036686aa4eaf4f945f920cf4b11be4e842de0aac`). The gem version at that tag
  is `4.2.1`. The gemspec still requires `recording_studio ~> 4.2`.

## [0.12.3] - 2026-10-02

Hosts that prove an email address outside Users screens call the public OTP
methods. Recording Studio Messages public contact is the first caller.

### Added
- `RecordingStudioUser.resend_otp!` re-issues a code with the resend cooldown
  and returns the same result as `issue_otp!`, including `challenge_id`.
- `RecordingStudioUser.otp_proof(challenge_id)` returns an object with `.purpose`
  for a live challenge, or `nil` when the challenge is missing, consumed, or
  revoked. It does not expose the digest or ciphertext.
- `RecordingStudioUser.otp_message(challenge_id)` returns the delivery hash
  (`:title`, `:body`, `:url`) so a host test or notification path can read the
  code copy without loading `OtpChallenge`.
- `RecordingStudioUser.complete_email_proof!(user:, challenge_id:,
  profile_attributes:)` after a successful `verify_otp!`. It confirms the
  account without changing `registered_with` or the password. A new profile
  stores the submitted `first_name` / `last_name`. A one-word name has no
  surname. Time zone stays unset. An existing profile is left alone.
- Migration `allow_blank_profile_surname_and_time_zone` lets Profile
  `last_name` and `time_zone` be null.
- `RecordingStudioUser::RateLimited` is the rate-limit error hosts rescue.
  It is the same class as `Services::OtpRateLimiter::RateLimited`.

### Changed
- `issue_otp!` results respond to `challenge_id` as well as `challenge`.
- Registration OTP can be issued for any unconfirmed account, including an
  unconfirmed password account. Users sign-up screens still send those
  addresses to sign in. `complete_registration!` still requires an OTP
  account and still fills a default surname and UTC.

### Upgrade notes
- Bump to `0.12.3`.
- Run `bin/rails generate recording_studio_user:migrations` and migrate.
  Hosts that already have People/Profile tables receive
  `allow_blank_profile_surname_and_time_zone`.
- Callers that prove email outside Users screens should use `issue_otp!`,
  `verify_otp!`, `resend_otp!`, `otp_proof`, `otp_message`, and
  `complete_email_proof!`. Do not read `OtpChallenge` or the rate limiter.
- Rescue `RecordingStudioUser::RateLimited` when a code request is too soon.
  Rescue `ArgumentError` from `complete_email_proof!` when the challenge was
  not verified first.

## [0.12.2] - 2026-09-22

### Added
- Create-password soft-detects `recording_studio_terms_and_conditions`. When
  that gem is installed and live Terms are pending, `extra_fields` renders
  the continue-notice and Sign up writes an Acceptance with provenance
  `continue_notice`. Without TnC the helper and accept hook are no-ops.
  Users does not add a gemspec or root Gemfile dependency on TnC.
- Dummy app installs released `recording_studio_terms_and_conditions` `v0.7.0`
  (and Flatpack `v0.1.196`) as an end-to-end signup demo of that automatic
  wiring. TnC `Gate.root_for_signup` falls back when the current workspace
  has no live Terms. Dummy does not override the Accept screen. Dummy runs
  the TnC `kind` migration (`terms_and_condition` / `privacy_policy`).
- Auth layout and dummy layouts link `flat_pack/application` so Flatpack
  primary buttons (Sign up, Accept Continue) paint as filled CTAs.

### Upgrade notes
- Bump to `0.12.2`.
- No host change. Install TnC `0.7.0+` and publish live Terms. Create-password
  shows the notice even when the current workspace is not the one with live
  Terms. Do not copy `extra_fields` or `acceptances/show`.
- Serve `flat_pack/application` on auth and product layouts (alongside
  `flat_pack/variables` and `flat_pack/rich_text`) so primary CTAs fill.
- Dummy-only pin: TnC `v0.7.0`, Flatpack `v0.1.196`, and Publishable `v0.3.1`
  in `test/dummy`. Run `recording_studio_terms_and_conditions:migrations` and
  migrate for the Terms `kind` column.

## [0.12.1] - 2026-09-21

### Added
- Blank `recording_studio_user/auth/registrations/extra_fields` slot on the
  create-password step. Addons may override that partial to inject fields
  before Sign up. The default partial is empty. Users does not render terms
  markup or depend on `recording_studio_terms_and_conditions`.

### Upgrade notes
- Bump to `0.12.1`.
- No host change is required. The create-password form is unchanged unless
  you override `recording_studio_user/auth/registrations/extra_fields`.

## [0.12.0] - 2026-09-17

### Added
- `config.auth_logo` (`:square` default, or `:wide`) chooses the Site Settings
  slot on unsigned sign-in and sign-up screens.

### Changed
- When `auth_logo` is `:wide`, `auth_site_logo` renders a proportioned `<img>`
  from `wide_logo_for` using the same unsigned Active Storage blob path as the
  square Avatar. The wide `<img>` uses `max-h-16` (64px, same height as square
  Avatar `:xl` `h-16`). A blank wide slot omits the mark. There is no broken
  image and no square fallback. Dummy keeps the square default. Wide review
  shots are `doc/review/users_sign_in_wide.png` and
  `doc/review/users_sign_up_wide.png`.

### Upgrade notes
- Bump to `0.12.0`.
- Default remains `:square`. No host change is required.
- To show the wide mark on sign-in and sign-up, set `config.auth_logo = :wide`
  and seed a wide logo on the site root resolved by `auth_site_root_resolver`.
- Verify `/users/sign_in` and `/users/sign_up`. When wide is blank, expect no
  logo even if a square mark exists. Do not copy `_shell`.

## [0.11.0] - 2026-09-07

### Added
- Flatpack password reset request and new-password screens using the shared
  viewport-centered auth layout and shell.
- Password reset edit/update routes, completing the reset link flow owned by
  `recording_studio_user_auth_for`.
- A Flatpack resend-confirmation screen and auth-layout Devise confirmations
  controller for hosts using `:confirmable`.
- A **Forgot your password?** link on the password sign-in step.

### Changed
- Password reset no longer renders through the host `layouts/application`.

### Upgrade notes
- Bump to `0.11.0`.
- Map Devise confirmations to
  `recording_studio_user/auth/confirmations` alongside the existing OmniAuth
  callback controller. Password routes remain owned by
  `recording_studio_user_auth_for`.
- Remove host password-reset view overrides to use the gem's Flatpack screens.
- Verify `/users/password/new`, a reset link at `/users/password/edit`, and
  `/users/confirmation/new` use the same auth chrome as sign in.

## [0.10.0] - 2026-09-04

### Added
- Optional site logo above auth titles when `recording_studio_site_settings` is
  installed. Auth `_shell` renders the square mark via `auth_site_logo`.
- `config.auth_site_root_resolver` to pick the site root recording for that mark.
  Default looks up `AdminRoot` named Admin, then the first AdminRoot.
- Dummy vendors and mounts `recording_studio_site_settings`, seeds square and
  wide logos on the Admin root, and opens Admin on the Site section.

### Changed
- Requires `recording_studio_accessible` `~> 0.8` and Flatpack `>= 0.1.144`.
- Auth email fields use placeholder `you@company.com` and hide the Email label
  (aria-label keeps the field named for assistive tech).
- Auth site logo and title (and subtitle) are centered above the form.

### Upgrade notes
- Bump to `0.10.0`.
- Bump `recording_studio_accessible` to `>= 0.8` and run its migrations (adds
  `depends_on_recording_id` when missing).
- Bump Flatpack to `>= 0.1.144`.
- To show a logo on sign in / sign up, install `recording_studio_site_settings`,
  seed a square logo on a site root, and optionally set
  `config.auth_site_root_resolver`. Without that gem auth screens are unchanged.
- Verify with: `/users/sign_in` shows the square logo above **Welcome back** when
  Site Settings has a square mark for the resolved root.

## [0.9.0] - 2026-09-04

### Added
- `config.primary_login_type` (`:email` default, or `:otp`) nominates the second
  auth screen after email on both login and registration.
- Email-only first screens with **Continue with email**, then password or OTP
  verify. Password screens are `sessions/password` and `registrations/password`.
- `POST /users/sign_in` and `POST /users/sign_up` continue actions store
  `session[:auth_email]` and route by `primary_login_type`.

### Changed
- Primary `/users/sign_in` and `/users/sign_up` no longer collect password on
  the first screen. Password submits stay on `/users/sign_in/password` and
  `/users/sign_up/password` (`user_session` / `user_registration` route names).
- Auth shell titles and subtitles are left-aligned (`Welcome back`, `Sign up`,
  `Check your email`, `Enter your code`).
- Install initializer documents `primary_login_type`.

### Upgrade notes
- Bump to `0.9.0`.
- Set `config.primary_login_type = :email` (default) or `:otp`. `:otp` requires
  `otp_enabled`, `otp_login_enabled`, `otp_registration_enabled`, and `:otp` in
  `registration_authentication_methods`.
- Hosts that posted email + password to `POST /users/sign_in` or
  `POST /users/sign_up` should post password to `/password` (or use the continue
  then password flow). Direct OTP deep links are unchanged.
- Verify with: `/users/sign_in` shows email and **Continue with email** with no
  password field; continue with `:email` opens the password screen; with `:otp`
  opens verify.

## [0.8.2] - 2026-09-04

Auth screens stopped nesting a full-viewport shell inside the host layout, which
made sign in and sign up taller than the viewport and clipped the form.

### Added
- Layout `layouts/recording_studio_user/auth` is the one full-viewport centered
  auth chrome. It owns `min-h-dvh`, loads `tailwind` plus the Flatpack
  stylesheets, and sets `data-theme` on `html` (`rounded` unless a page sets
  `content_for :body_theme`).

### Changed
- `RecordingStudioUser::Auth::BaseController` renders `recording_studio_user/auth`
  instead of the host `layout "application"`. Sessions and registrations
  (password and OTP steps) follow.
- Auth `_shell` partial is content only (`w-full max-w-sm`, title, optional
  subtitle, form). It no longer adds `min-h-dvh`, so a padded host `main` can no
  longer push the form off screen. The shell also sets `content_for :title`.

### Upgrade notes
- Bump to `0.8.2`.
- No schema, route, or config changes.
- Gem auth screens no longer render inside the host `layouts/application`.
  Hosts that put shared chrome (nav, banners) in that layout and need it on sign
  in and sign up must override `app/views/layouts/recording_studio_user/auth.html.erb`.
  That override owns the vertical centering; `_shell` adds width only.
- Hosts must serve `tailwind`, `flat_pack/variables`, and `flat_pack/rich_text`
  stylesheets, the same set core's `recording_studio/default_layout` links.
- Remove any host CSS that compensated for the old double-viewport auth height.

## [0.8.1] - 2026-09-03

Cloud Agent install no longer points at fetch-skills.sh alone. Skills still
fetch at Build.

### Added
- `.cursor/install.sh` provisions a cold image and skips apt, ruby-build,
  db:prepare, and tailwind when Ruby, bundle, and Postgres are already usable.
  A skippable provision failure does not fail the Build. Fetch-skills always
  runs last, not with `|| true`.
- `.cursor/start.sh` starts PostgreSQL on each environment boot.
- Dummy Cloud Agent terminals for the rails server and Tailwind watch.

### Changed
- `.cursor/environment.json` install hook is `.cursor/install.sh`.

### Upgrade notes
- Bump to `0.8.1`.
- No host or schema changes. Rebuild the Cloud Agent environment with Draft
  off so Build loads the pack.

## [0.8.0] - 2026-09-03

### Added
- `recording_studio_user_auth_for :users` route helper mounts password and OTP sign-in / sign-up screens with Devise-compatible route names. Hosts skip Devise sessions, registrations, and passwords, then call the helper.
- Shared auth chrome partial `recording_studio_user/auth/_shell` (viewport-centered `min-h-dvh` / `max-w-sm`) used by every gem auth screen so hosts get one layout.
- Install generator injects `recording_studio_user_auth_for :users` when `devise_for :users` is present and the helper is not already mounted.

### Changed
- Password sign-in and sign-up controllers no longer require `otp_enabled`. OTP actions still require OTP to be on. Password chrome is the default reusable Users login for every host.
- Dummy routes use `recording_studio_user_auth_for :users` and drop leftover host Devise session/registration views.

### Upgrade notes
- Bump to `0.8.0`.
- Replace hand-copied auth routes with:

```ruby
devise_for :users,
           skip: %i[sessions registrations passwords],
           controllers: { omniauth_callbacks: "recording_studio_user/omniauth_callbacks" }
recording_studio_user_auth_for :users
```

- Remove host Devise session/registration views that only mirrored the dummy chrome. Gem views under `recording_studio_user/auth/` are the source of truth.
- Password login works with `otp_enabled` still `false`. Turn OTP on only after migrations and notifications gems, as in `0.7.0`.
- Verify with: `bin/rails routes | grep sign_in` shows gem auth routes, and `/users/sign_in` paints **Welcome back** without a Card.

## [0.7.0] - 2026-09-03

### Added
- Optional email OTP registration and login (`config.otp_enabled`, default `false`). Password and OTP are separate registration choices; `registered_with` is persisted as `password` or `otp`.
- `RecordingStudioUser.create_unconfirmed_user!`, `issue_otp!`, `verify_otp!`, `complete_registration!`, and `OtpDeliveryPayload` for secure notification delivery.
- Migration generator templates for `registered_with`, Devise confirmable columns, and `recording_studio_user_otp_challenges`.
- Auth controllers and Flatpack views for password/OTP registration and login when OTP is enabled. Primary `/users/sign_in` and `/users/sign_up` stay the `0.6.3` password forms; email OTP lives on `/users/sign_in/otp` and `/users/sign_up/otp`.
- `recording_studio_user:cleanup_otp` task for expired challenges and abandoned unconfirmed OTP users.
- Dummy vendors and mounts `recording_studio_notifications` `0.3.0`, `recording_studio_notifications_email` `0.3.0`, and `recording_studio_notifications_push` `0.2.0`. Development mail goes to Letter Opener. Seeds include confirmed `otp@admin.com`.

### Changed
- When `otp_enabled`, the engine idempotently enables Devise `:confirmable` and registers `registration_otp` / `login_otp` notification types with delivery-payload resolvers.
- Password registration calls `skip_confirmation!` when `password_registration_confirmation` is `:existing_policy`. OTP registration stays unconfirmed until the user enters a valid registration code.
- Login codes are available to **any** confirmed, active account, including password accounts. `registered_with` records how an account was created rather than restricting how it signs in. Registration codes are still OTP-account only, and OTP accounts still cannot sign in with a password.
- Login notifications open a recipient-only code page while the challenge is active. The plaintext code is never stored on the notification row.
- Email OTP request and verify screens use the same viewport-centered `max-w-sm` form as `0.6.3` sign-in.

### Upgrade notes
- Bump to `0.7.0`. Run `rails generate recording_studio_user:migrations` and migrate before setting `config.otp_enabled = true`.
- Requires `recording_studio_notifications` `>= 0.3.0` and `recording_studio_notifications_email` when OTP is enabled. Optional push uses `recording_studio_notifications_push` `>= 0.2.0` for login codes.
- Map host Devise routes to `recording_studio_user/auth/*` controllers (see dummy `config/routes.rb`). Keep OmniAuth callbacks on `recording_studio_user/omniauth_callbacks`.
- Hosts that generated `*_add_authentication_method_to_users.rb` and have not run it should delete that file, then generate and migrate `add_registered_with_to_users`. If the old column already exists, that same migration renames it. Verify with: `User.column_names.include?("registered_with")` and `!User.column_names.include?("authentication_method")`.
- Hosts that relied on password accounts being refused login codes must set `otp_login_enabled = false` to keep that behaviour. Verify with: request a code for a confirmed password account and assert `RecordingStudioUser::OtpChallenge.where(user: user, purpose: "login")` is empty.

## [0.6.3] - 2026-09-02

### Added
- `RecordingStudioUser::Configuration#login_title` (default `"Welcome back"`) for the Devise login heading. Blank values fall back to the default. The install generator comments the option.

### Changed
- Dummy Devise login and sign-up restore the `0.6.0` chrome on top of live `0.6.2` OmniAuth. No Card, no Remember me, no seed Badge. Temporary Tailwind viewport centering on those Devise views only (`min-h-dvh` / inner `max-w-sm`). Centered `login_title` / **Sign up**, primary **Sign in** / **Sign up**, then a centered cross-link. Then `continue_with_providers`.
- `continue_with_providers` again renders Flatpack Divider `label: "Or"` before the credential-gated Continue-with buttons. Buttons still submit CSRF-protected `form_with` POSTs from `0.6.2`. Dummy development credentials still show Google only.
- `require_password_confirmation` default is `false` again. Dummy signup has no confirmation field unless the host sets the flag.
- Users gemspec and dummy pin Flatpack `~> 0.1.143` (git tag `v0.1.143`, includes Divider).

### Upgrade notes
- Bump to `0.6.3`. Pin Flatpack `~> 0.1.143` (git tag `v0.1.143`).
- Optional `config.login_title` (default `"Welcome back"`) for the Devise login heading.
- `config.require_password_confirmation` now defaults to `false`. Set `true` if the host still wants a confirmation field on Devise sign-up.
- Render `recording_studio_user/omniauth/continue_with_providers` in host Devise login and sign-up views. The partial includes the Or divider and one Continue button per configured provider. OmniAuth, identities, credentials gating, and Sign-in methods from `0.6.2` are unchanged.

## [0.6.2] - 2026-08-31

### Added
- Devise OmniAuth sign-in for Google, Microsoft, Apple, LinkedIn, and Instagram. Hosts leave `omniauth_providers` empty so buttons follow Rails credentials under `omniauth:`; an empty credentials hash leaves email/password sign-in unchanged.
- Provider identities and an owner-only **Sign-in methods** page for connecting and disconnecting configured providers.
- Automatic identity linking to an existing User with the same normalized email. Unknown emails create a User and Profile only when `omniauth_create_account` is enabled.
- Credential-first, environment-variable fallback examples for every supported provider in the generated initializer. OAuth tokens are not stored.

### Changed
- Continue, Connect, and Disconnect actions submit real CSRF-protected forms so they work in Turbo-only hosts without rails-ujs.
- The identities migration uses a new guarded migration version. It restores the table for hosts that followed the 0.6.1 drop instruction and repairs indexes and the foreign key on retained 0.6.0 tables.
- Dummy home and `/docs/*` pages again use `flat_pack_sidebar` (Install, Config, diagnostics, Sign out, Root Switchable). Profile and other product surfaces stay on `recording_studio/default_layout`.
- Continue-with buttons follow Rails credentials under `omniauth:`. An empty `omniauth_providers` hash reads those keys; blank or commented credential entries stay hidden. Dummy development credentials keep live Google secrets and commented examples for Microsoft, Apple, LinkedIn, and Instagram.
- Sign-in methods lists only identities whose provider is still configured, and disconnect no longer counts an identity for a dropped provider as a remaining sign-in method. An identity for an unconfigured provider cannot sign anyone in, because no strategy or callback route exists for it.
- Dummy never enables OmniAuth test mode or `OMNIAUTH_TEST_MODE`. Dummy tests set `OmniAuth.config.test_mode` in `test/test_helper.rb` only.
- Dummy README, gem README, and dummy Config docs point at the BowerBird Dev GCP **RecordingStudioUsers** OAuth client used by `test/dummy`.

### Upgrade notes
- Bump to `0.6.2`, run `bin/rails generate recording_studio_user:migrations`, then `bin/rails db:migrate`.
- If a provider was configured in `0.6.0` and is no longer in credentials, its identity rows are now hidden and inert. Delete them with `bin/rails recording_studio_user:prune_unconfigured_identities`.
- Add provider secrets under `omniauth:` in Rails credentials. Leave `config.omniauth_providers` empty so buttons appear from those keys. Set `omniauth_create_account = false` to reject provider emails that do not match an existing User.
- Route `devise_for :users` callbacks to `recording_studio_user/omniauth_callbacks`.
- Render `recording_studio_user/omniauth/continue_with_providers` in host Devise login and sign-up views. Link the engine's **Sign-in methods** page from the profile if the host overrides the supplied profile view.
- First login requires a provider email. Instagram may not provide one; Apple may return one only on first consent or use a private relay. Connecting from a signed-in profile does not require an email.

## [0.6.1] - 2026-08-31

### Removed
- OmniAuth multi-provider sign-in added in `0.6.0` (Google, Microsoft, Apple, LinkedIn, Instagram). Removes identities table support, Sign-in methods page, OAuth callbacks, `continue_with_providers` partial, and related configuration (`omniauth_providers`, `omniauth_create_account`, `login_title`). Host Devise email/password sign-in is unchanged.

### Changed
- `require_password_confirmation` default restored to `true` (was `false` in `0.6.0`).
- Flatpack pin restored to `~> 0.1.141` (was `~> 0.1.143` in `0.6.0`).

### Upgrade notes
- Bump to `0.6.1`. No new migrations — the gem no longer ships or references `recording_studio_user_identities`.
- Remove OmniAuth strategy gems (`omniauth`, `omniauth-rails_csrf_protection`, and provider gems) from the host Gemfile if you added them for `0.6.0`.
- Remove `config.omniauth_providers`, `config.omniauth_create_account`, and `config.login_title` from `config/initializers/recording_studio_user.rb`.
- Revert `devise_for :users` OmniAuth callback routing (`controllers: { omniauth_callbacks: … }`) and remove `render "recording_studio_user/omniauth/continue_with_providers"` from host Devise login/sign-up views.
- Drop the identities table if you no longer need OAuth account links: `bin/rails db:drop_table recording_studio_user_identities` (or a host migration). The table is inert once OmniAuth config is removed.
- Users who signed in only via OAuth (no password) cannot sign in with email/password until a host admin sets a password or the feature returns in a later release.

## [0.6.0] - 2026-08-29

### Added
- OmniAuth sign-in for **Google, Microsoft, Apple, LinkedIn, and Instagram**. Users owns OmniAuth config, identities, callbacks, find-or-create, Sign-in methods, and the Flatpack `continue_with_providers` partial. Host keeps Devise `User` and `devise_for :users`.
- `RecordingStudioUser::Configuration#omniauth_providers` (default `{}`) and `#omniauth_create_account` (default `true`). When providers is empty, login looks as today. Dummy enables all five with OmniAuth test-mode mocks (or `ENV`).
- Strategy gems: `omniauth-google-oauth2`, `omniauth-microsoft_graph`, `omniauth-apple`, `omniauth-linkedin-openid`, `omniauth-instagram-api`, plus `omniauth` / `omniauth-rails_csrf_protection`. Providers register by config key — not a Google-only branch.
- `recording_studio_user_identities` table and `RecordingStudioUser::Identity` (provider + uid unique; one User, many identities). Identities are not recordables and are not in the People tree.
- Find-or-create used by the callback: Identity by provider+uid → else User by email (link Identity) → else create via `Directory.create_user!` / `record_profile!` when `omniauth_create_account` → else fail closed. Connect while signed in attaches to the current User (no invented email); uid already on another User is rejected. Disconnect deletes that Identity and refuses if it is the only sign-in method and the user has no password.
- Owner-only **Sign-in methods** page at `profile/sign-in-methods` (Flatpack Card + List with configured provider logo). Connected rows use Disconnect; each configured but unlinked provider gets the same row with Connect (secondary, sm). Edit Profile stays photo + name + timezone only (no Sign-in methods link). Avatar uses profile name for initials / alt — never the word "Avatar". My Profile show stays read-only with **Edit** and **Sign-in methods** actions (no `page_nav_back_*`; core Flatpack PageNav still paints history.back — see notes).
- Optional `omniauth_providers[:provider][:logo]` (URL or inline SVG). Gem ships default SVGs for all five. Flatpack List has no first-class image-URL lead; SVG uses `icon:`, image URLs use `leading:` with an `<img>`. `:logo` is stripped before Devise strategy registration.
- **Email caveats:** first login without email fails closed (`MissingEmailError`). Instagram often has no email; Apple may send it only once / as a relay. Connect-from-profile still works with a blank `Identity.email`.
- `RecordingStudioUser::Configuration#login_title` (default `"Welcome back"`) for the host Devise login heading. Blank values fall back to the default. Install generator comments the option.

### Changed
- Host `devise_for` must route OmniAuth callbacks to Users: `controllers: { omniauth_callbacks: "recording_studio_user/omniauth_callbacks" }`. ProfiledUser adds `:omniauthable` when providers are present and sets `password_required?` false while an identity exists.
- Migrations generator also copies the identities table.
- Dummy Devise login and sign-up use ordinary Tailwind viewport centering (`min-h-dvh flex items-center justify-center`, inner `max-w-sm w-full`) without a Card: centered title → fields → primary button → centered cross-link → `Divider` (`label: "Or"`) → full-width secondary Continue-with buttons (provider logo via `icon:`). Login omits Remember me and the seed credential Badge. `require_password_confirmation` defaults to `false` (dummy signup has no confirm field; hosts may set `true`). Requires Flatpack `~> 0.1.143` (tagged `v0.1.143`, includes Divider). Button `icon:` SVG logos use a small engine shim until Flatpack Button mirrors List::Item.

### Upgrade notes
- Bump to `0.6.0`. Requires Flatpack `~> 0.1.143` (git tag `v0.1.143`).
- Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate` for `recording_studio_user_identities`.
- Set `config.omniauth_providers` (per-provider `client_id` / `client_secret` from credentials or ENV; optional `logo` and strategy options such as Apple `team_id` / `key_id` / `pem`) and `config.omniauth_create_account` as needed. Point `devise_for :users` OmniAuth callbacks at `recording_studio_user/omniauth_callbacks`.
- Optional `config.login_title` (default `"Welcome back"`) for the Devise login heading.
- `config.require_password_confirmation` now defaults to `false`. Set `true` if the host still wants a confirmation field on Devise sign-up.
- Mount Sign-in methods at the engine profile route (`…/profile/sign-in-methods`). Link it from My Profile; keep Connect/Disconnect off show and off Edit.
- Render `recording_studio_user/omniauth/continue_with_providers` on host Devise login/sign-up when any provider is configured (replaces the old Google-only partial name). The partial includes the labeled Or divider and one Continue button per provider. Secrets stay out of the repo.
- OAuth tokens are not stored. Login needs provider, uid, and email (except Connect-while-signed-in, which tolerates a blank email).

**Note:** `0.6.1` removes everything above. Do not upgrade to `0.6.0` — go straight to `0.6.1` or later.

## [0.5.1] - 2026-08-29

### Changed
- Dummy and development Gemfiles pin Flatpack `v0.1.141` (annotated tag `31ea491672030525cd0fd0b300e0ae7041b65981`, commit `c50fee8a4b1bbd73d1122d6d0b8fff5873b26220`). The gemspec requires `flat_pack ~> 0.1.141`. FormField DRY from Flatpack 0.1.140 lets Timezone Select and password TextInputs share one chrome/height; this release is the pin only — no Users restyle of Select or TextInput.

### Upgrade notes
- Require Flatpack `~> 0.1.141` (pin git tag `v0.1.141`). No host view or config changes for this bump.

## [0.5.0] - 2026-08-22

### Added
- Enabled Recording Studio Attachable on **Profile** with `include RecordingStudio::Capabilities::Attachable.to(allowed_content_types: ["image/*"], enabled_attachment_kinds: %i[image], max_file_count: 1)`. People stays without Attachable. `max_file_count` is a per-upload batch limit, not a lifetime cap; the product still shows one image.
- Public helpers `profile_image_recording_for`, `attach_profile_image!`, and `replace_profile_image!`. The image is an Attachable child of the Profile recording (`import_attachment`), not a parallel table.
- Profile **show** renders one Flatpack elevated Card: Avatar (image or person-icon fallback) above unlabeled name, email, and time zone in one column on every width. **Edit** hosts a `profile-photo` Turbo frame with Flatpack Avatar (`attachment_preview_url`, `size: :"2xl"`, `shape: :circle`) plus Attachable `render_attachment_file_button` for Add/Change. These screens are not a gallery or library.
- Dummy mounts `RecordingStudioAttachable::Engine`, runs Active Storage plus Attachable migrations, wires direct uploads, and seeds Avery Admin (`admin@admin.com`) with a real image on their Profile recording. `doc/review/profile-edit-upload.mp4` records a throwaway empty Edit Profile using the camera slot — the Avatar updates on the same URL, not via seeded stills.

### Changed
- Profile PageNav right slot is empty. Profile is owner-only: Accessible still records the first owner with `bootstrap_owner_access!`, but show/edit no longer render `recording_access_management_link` or any grant/invite control.
- Dummy overrides Attachable's attachment show so only core `recording_studio/default_layout` PageNav renders if that leftover URL is opened. Profile screens do not link there.
- Dummy `recording_studio/_default_layout_head` sets `html data-theme="rounded"` so Flatpack `--button-primary-*` aliases inherit charcoal. Core's body attribute alone leaves `:root` primary blue.
- Dummy Devise sign up (`/users/sign_up`) uses Flatpack `EmailInput`, `PasswordInput` (password + confirmation), and a primary **Sign up** button on `layouts/application`. It is still Devise registerable, not a Users product registration flow.
- `require_password_confirmation` (default `true`) hides the Devise confirmation field and does not require the param when the host turns it off.
- Empty Profile photos use Flatpack Avatar's person-icon fallback (no name/initials). Edit's Add/Change control persists through Attachable import / `replace_attachment_file` and stays on Edit Profile. Edit hosts a `profile-photo` Turbo frame; Attachable only supplies `attachment_preview_url` and `render_attachment_file_button`. An `mb-8` wrapper around the frame keeps the gap under the whole slot.
- Profile show puts **Edit** in the PageTitle actions slot (not in the card) and drops the subtitle. A Flatpack Grid `cols: 2` wraps the Card only (desktop width cap). Inside the card, Avatar sits above unlabeled name, email, and time zone — one column on desktop and phone. No inner Grid and no flex row. No city field. Edit wraps the Attachable photo slot, stacked fields, and Update / Cancel in a Flatpack Grid `cols: 2` so the form occupies one cell (width constraint). Fields stay full-width rows — not two columns of first/last name. Update profile and Cancel are two separate Flatpack buttons, not a ButtonGroup. Edit keeps the plain subtitle: "Change your name, time zone, or photo."
- Dummy and development Gemfiles pin `recording_studio_attachable` to published tag `v0.5.0` (annotated tag `542777b2557ea235050fd4f42753653df90fe957`, commit `76c3b234e392df823013a36f2d8d1a6b57c951f0`) so `render_attachment_file_button` owns Add/Change text buttons. The gemspec requires `~> 0.5.0`.
- Dummy and development Gemfiles pin Flatpack `v0.1.135` (annotated tag `534ce32b29d0d1666c24d04e75485ddd57fa4e2f`, commit `e9318c39498e14d13ad2bee69ce945bb62081402`). The gemspec requires `flat_pack ~> 0.1.135` so Edit Profile can pass Avatar `size: :"2xl"` (`h-24 w-24`, 96px). Show stays `:xl`.

### Upgrade notes
- Enable Attachable on Profile only, using the `.to` mixin and the image-only options above. Do not enable it on People.
- Require RecordingStudioAttachable `~> 0.5.0` (pin git tag `v0.5.0`). Run `bin/rails generate recording_studio_attachable:install`, `bin/rails generate recording_studio_attachable:migrations`, and `bin/rails active_storage:install` if those are missing. Mount the engine and keep `@rails/activestorage` plus `ActiveStorage.start()` as the Attachable README describes.
- Remove `recording_access_management_link` (and any Access control) from Profile PageNav. First-owner bootstrap stays; do not add invite/grant UI on Profile.
- Use `attach_profile_image!` or `recording.import_attachment` to place one image under the Profile recording. On Edit Profile host a `profile-photo` Turbo frame with Flatpack Avatar (`src: attachment_preview_url(recording, variant: :square_med)`, `size: :"2xl"`, `shape: :circle`) and `render_attachment_file_button(recording, return_to: edit_profile_path)`. Wrap the frame in `mb-8`. Do not call `render_parent_attachment` or `render_attachment_image_slot`. Require Flatpack `~> 0.1.135` (this branch pins tag `v0.1.135`). Attachable owns the Add/Change labels — do not invent Users button copy. On My Profile wrap one elevated Card in a Grid `cols: 2` width cap and stack Avatar above unlabeled name, email, and time zone. Do not put Avatar and text in that Grid. Do not compose a Users-owned photo form or link replace to `attachments#show`. Show can keep `:xl`.
- If Attachable uses core `recording_studio/default_layout`, you can still override the leftover attachment show view so it does not render a second PageNav. Profile screens do not navigate there.
- Hosts that use core `recording_studio/default_layout` should add `app/views/recording_studio/_default_layout_head.html.erb` that sets `document.documentElement.setAttribute("data-theme", "rounded")`. Core puts the named theme on `body`; Flatpack `--button-primary-*` aliases live on `:root` and otherwise stay the default blue. Do not copy the layout or invent a host theme.

## [0.4.0] - 2026-08-21

### Changed
- Profile show no longer renders `notice` itself. Core `recording_studio/default_layout` already shows `flash[:notice]` as a FlatPack alert, so Devise sign-in no longer flashes twice.
- Dummy host chrome uses `RecordingStudio::UsesDefaultLayout` (Devise keeps `application`). Profile show/edit are PageNav back/close only — no sidebar, Sign out, or Root Switchable. `RecordingStudioUser.config.layout` is `recording_studio/default_layout`. Dummy does not fork that layout; rounded comes from core's `body data-theme` (default `"rounded"`) and `html data-theme="rounded"` on Devise `application.html.erb`.
- Profile PageNav right slot uses Accessible's public `recording_access_management_link`. Dummy mounts `RecordingStudioAccessible::Engine` and ships the `--link-helper` helper.
- First-owner access on a new Profile recording uses `RecordingStudioAccessible.bootstrap_owner_access!` (role `:admin`). Later membership still uses `grant_access`.
- Removed the Users paper-over that swapped `access_management_authorizer` / retried `grant_first_owner` when the Profile had no admin yet.
- Pinned `recording_studio_accessible` to `~> 0.7` (tag `v0.7.0`). Accessible 0.7.0 allows bootstrap on an accessible child under a shared root (Profile under People).

### Upgrade notes
- If a host profile view still renders `notice` / `flash[:notice]`, remove that alert so only the layout flash remains.
- For UsesDefaultLayout chrome, include `RecordingStudio::UsesDefaultLayout` on the host controller (Devise can keep `application`) and set `RecordingStudioUser.config.layout = "recording_studio/default_layout"`. Do not copy core's default layout into the host.
- Mount Accessible and run `bin/rails generate recording_studio_accessible:access_management --link-helper` so profile screens can call `recording_access_management_link`.
- Upgrade RecordingStudioAccessible to `0.7.0` before installing this gem. 0.6.1 still rejects Profile bootstrap with `Recording must be a root recording`.
- Call `create_user!` / `record_profile!` for signup and backfill. Those helpers bootstrap the Profile recording only — never People.
- Replace any host use of `ProfileAccess.ensure_owner_access!` or an `access_management_authorizer` mutex with `bootstrap_owner_access!` on the Profile recording, then `grant_access` for later members.
- Do not bootstrap People. Do not bootstrap owned-root children. Do not enable Accessible on People.

## [0.3.0] - 2026-08-21

### Added
- Enabled Recording Studio Accessible on **Profile** with `RecordingStudio.enable_capability(:accessible, on: self)`. People stays a shared root without Accessible.
- `create_user!` and `record_profile!` grant the user `:admin` on their Profile recording through `RecordingStudioAccessible.grant_access`.
- Profile show, edit, and update authorize with `RecordingStudioAccessible.authorized?` on that Profile recording. The leftover 0.1.5 screens now read and revise Profile snapshot fields so those requests do not 500 on missing User columns.

### Changed
- Removed the Devise `current_user`-only profile ACL. Authentication is still Devise; authorization is Accessible.
- Users administration is unchanged: Admin root + Accessible, not `user.admin?`.
- Updated the development and dummy app RecordingStudioAdmin pin to 2.0.1. Direct browser visits to admin frame endpoints now redirect to their styled parent screen while Turbo Frame requests still return fragments.

### Upgrade notes
- Register `RecordingStudioUser::Profile` (and People) in `config.recordable_types`. Keep `access_actor_types` configured so User can receive grants.
- Create or backfill profiles with `create_user!` / `record_profile!` so each user receives an Accessible grant on their Profile recording. A Profile row without a grant is forbidden on the mounted profile routes.
- Do not enable Accessible on People. Do not grant on the shared People root.
- Existing hosts that created Profile recordings in 0.2.0 without grants should call `record_profile!` (or `ProfileAccess.ensure_owner_access!`) once per user.
- Upgrade RecordingStudioAdmin to 2.0.1 or newer so opening `/screens/:key/chart`, `/table`, `/table_count`, and widget frame URLs as pages returns the styled parent screen.

## [0.2.0] - 2026-08-21

### Breaking
- User is now the Devise actor only. Host User no longer stores `first_name`, `last_name`, `time_zone`, or `additional_profile_attributes`.
- This gem now owns **People** (`root: true`, `shared: true`, label `"People"`) and **Profile** as a child under People, with `user_id` on the Profile snapshot.
- `display_name_for` reads the current Profile snapshot, not User name columns.
- Signup-shaped writes go through `RecordingStudioUser.create_user!` / `record_profile!`, which call `people_root.record(Profile)` and `revise`. Do not insert `Recording` or `Event` rows directly.

### Added
- People and Profile recordable models, engine migrations, and `recording_studio_user:migrations`.
- Dummy pins for RecordingStudio `v4.2.0`, Accessible `v0.6.1`, Attachable `0.4.0`, and FlatPack `v0.1.133`. Accessible and Attachable are bundled but not enabled on People or Profile. Dummy registers `RecordingStudioAttachable::Attachment` so declaration validation can boot.

### Changed
- Gemspec now requires `recording_studio ~> 4.2` plus `recording_studio_accessible` and `recording_studio_attachable`. Dropped unused `pagy`.
- Users admin table no longer reads a User time zone column.

### Upgrade notes
- Remove `first_name`, `last_name`, `time_zone`, and `additional_profile_attributes` from the host User table and model. Those fields live on Profile.
- Register `RecordingStudioUser::People` and `RecordingStudioUser::Profile` in `config.recordable_types`.
- Run `bin/rails generate recording_studio_user:migrations` and `db:migrate`.
- Create users with `RecordingStudioUser.create_user!(email:, password:, first_name:, last_name:, time_zone:)` or `User.create!` then `people_root.record(Profile)`.
- Accessible grants and Attachable avatars are not enabled in 0.2.0. Do not add a custom ACL while waiting for those slices.

## [0.1.5] - 2026-08-21

### Changed
- Restored the users-admin capability to a read-only report: the gem no longer ships user show/edit routes or role-gated admin profile editing.
- Pointed the users section at the RecordingStudioAdmin screen path so the users report is enabled, and kept the total-users widget on the mounted `recording_studio_users.admin_path` helper.
- Used the dummy host sidebar layout for profile pages and the mounted profile helper for **My profile**.
- Preserved the original Devise users migration and kept profile columns in a host-owned additive migration.
- Installer now also injects resolved relative Tailwind `@source` paths for this engine and FlatPack when those locations can be determined.
- Dummy app pins FlatPack Stimulus controllers under `controllers/flat_pack`, generates gem Tailwind sources before each CSS build, and watches CSS without requiring watchman.
- Bumped development and dummy pins to RecordingStudio `4.2.0`, Accessible `0.6.1`, Root Switchable `0.5.0`, FlatPack `0.1.133`, and RecordingStudioAdmin `2.0.0`.
- Dummy sidebar items and buttons use FlatPack 0.1.133's `text:` / `href:` arguments.
- Dummy seeds and integration tests grant first-owner access with `RecordingStudioAccessible.bootstrap_owner_access!` instead of `AccessCreationContext.allow`.

### Upgrade notes
- Remove any host links or tests that called gem-owned admin user show/edit/update routes. Users administration is a read-only report.
- If the users report screen does not appear, make sure the `:users` section links with `context.admin_screen_path("recording_studio_users")` so RecordingStudioAdmin enables that screen.
- Rebuild host Tailwind CSS after install (`bin/rails tailwindcss:build`). If FlatPack layout utilities are missing, add an `@source` that points at the installed `flat_pack` `app/components` directory.
- Pin FlatPack controllers with `under: "controllers/flat_pack"` so Stimulus can load `flat-pack--*` controllers.
- Upgrade RecordingStudio to `~> 4.1`, Accessible to `~> 0.6` (prefer `0.6.1` for `bootstrap_owner_access!`), and RecordingStudioAdmin to `~> 2.0` before installing this gem. Run the RecordingStudio harden-indexes migration (`rails g recording_studio:migrations` or the equivalent host migration) and `db:migrate`.
- Use `RecordingStudioAccessible.bootstrap_owner_access!(recording:, actor:)` for the first `:admin` grant on an empty owned root. Use `grant_access` for later invites.
- FlatPack `0.1.133` buttons take `href:` (not `url:`) and sidebar items take `text:` (not `label:`).

## [0.1.4] - 2026-08-14

### Added
- Added a shared RecordingStudioAdmin users screen with sitewide totals, creation-over-time reporting, filtering, user details, and protected table actions.
- Added dummy-app workspace and Admin-root fixtures demonstrating RecordingStudioAccessible access filtering.

### Changed
- Updated the profile page layout and added root-aware profile and users-administration navigation to the dummy app.
- Restricted user profile edits to actors with `:admin` access while retaining report and detail access for actors with `:view` access.
- Moved users administration rendering and navigation to the configured RecordingStudioAdmin surface.

### Security
- Added authorization and site blast-radius checks around users reporting and user-table actions.

## [0.1.3] - 2026-08-14

### Changed
- Released RecordingStudioUser version `0.1.3`.

## [0.1.2] - 2026-07-21

### Changed
- Bumped the dummy app FlatPack dependency from `v0.1.33` to `v0.1.129`

## [0.1.1] - 2026-04-28

### Changed
- Bumped the dummy app FlatPack dependency from `0.1.2` to `0.1.33` and pinned it by tag in `test/dummy/Gemfile`

## [0.1.0] - 2025-12-04

### Added
- Initial release
- Rails mountable engine structure
- PostgreSQL with UUID primary keys support
- TailwindCSS v4 integration
- GitHub Codespaces devcontainer configuration
- Docker Compose setup with PostgreSQL and Redis
- Install generator for host applications
- Comprehensive README and documentation
- Basic test suite with Minitest

[Unreleased]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.42.1...HEAD
[0.42.1]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.42.0...v0.42.1
[0.42.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.41.0...v0.42.0
[0.41.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.40.0...v0.41.0
[0.30.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.29.0...v0.30.0
[0.29.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.28.1...v0.29.0
[0.28.1]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.28.0...v0.28.1
[0.28.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.27.3...v0.28.0
[0.27.3]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.27.2...v0.27.3
[0.27.2]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.27.1...v0.27.2
[0.27.1]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.27.0...v0.27.1
[0.27.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.6...v0.27.0
[0.26.6]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.5...v0.26.6
[0.26.5]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.4...v0.26.5
[0.26.4]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.3...v0.26.4
[0.26.3]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.2...v0.26.3
[0.26.2]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.1...v0.26.2
[0.26.1]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.26.0...v0.26.1
[0.26.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.25.2...v0.26.0
[0.25.2]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.25.1...v0.25.2
[0.25.1]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.25.0...v0.25.1
[0.25.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.24.1...v0.25.0
[0.20.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.19.0...v0.20.0
[0.19.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.18.3...v0.19.0
[0.17.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.16.1...v0.17.0
[0.16.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/bowerbird-app/RecordingStudio_users/compare/v0.14.0...v0.15.0
[0.12.8]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.12.8
[0.12.7]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.12.7
[0.12.3]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.12.3
[0.12.2]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.12.2
[0.12.1]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.12.1
[0.8.1]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.8.1
[0.8.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.8.0
[0.7.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.7.0
[0.6.3]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.6.3
[0.6.2]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.6.2
[0.6.1]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.6.1
[0.6.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.6.0
[0.5.1]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.5.1
[0.5.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.5.0
[0.4.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.4.0
[0.3.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.3.0
[0.2.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.2.0
[0.1.5]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.1.5
[0.1.4]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.1.4
[0.1.3]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.1.3
[0.1.2]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.1.2
[0.1.1]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.1.1
[0.1.0]: https://github.com/bowerbird-app/RecordingStudio_users/releases/tag/v0.1.0
