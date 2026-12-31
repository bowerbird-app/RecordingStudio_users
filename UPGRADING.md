# Upgrading

## 0.60.0

Bump to `0.60.0`. No Users migration. Development and dummy GitHub tags move to the current Recording Studio gem releases, including Recording Studio `v7.17.0` and FlatPack `v0.5.42`. Gemspec runtime floors stay the same.

## 0.59.0

Bump to `0.59.0`. No Users migration.

`config.headless_registration_enabled` defaults to `false`. Set it to `true` only when a CLI or agent should register with two JSON requests. OTP registration must already be on. The start path is `POST {mount_path}/headless/registrations`. The verify path is `POST {mount_path}/headless/registrations/verify`. Both require `Content-Type: application/json`. Success returns `{ "status": "registered" }` and does not create a browser session. Invited people still finish in the browser. Sign-in, sessions, and existing accounts are unchanged.

## 0.58.0

Bump to `0.58.0`. No Users migration. Install Admin `2.34.0` or newer.

A completed sign-up can notify admins. That notice needs `recording_studio_notifications` `0.32.0` or newer. Without that gem, or without an AdminRoot, sign-up stays the same and no notice is written. Admins pick channels and cadence in notification settings, or turn the notice off. Translate `recording_studio_user.notifications.new_user_registration`.

The notice fires after password, OTP, OAuth, invite, and email-proof registration complete. Profile edits and `create_user!` do not send it. A notice failure does not roll back the new account.

## 0.57.1

Bump to `0.57.1`. No Users migration.

My Profile draws FlatPack's default history Back button on the left. Right-hand actions are unchanged. There is still no Close X. Hosts that override `profiles/show.html.erb` should call `flat_pack_page_nav(round: true, style: :default)` without `anchor_href` if they want the same chrome.

## 0.57.0

Bump to `0.57.0`. No Users migration. Sign-in, sessions, and accounts stay as they are until impersonation is turned on.

`config.impersonation_enabled` defaults to `false`. Set it to `true` when a site admin should view the app as someone else. The Users screen then shows **Impersonate** on other people. The admin must be signed in, inside AdminRoot, and allowed at site blast radius. Self-impersonation and a second impersonation are refused. Start redirects to `after_impersonate_path` (default `/`). Stop redirects to `after_stop_impersonating_path` (default the Admin Users screen). Both settings accept an internal path or a callable `(person, controller)`. An external URL is rejected and the session is left unchanged.

```ruby
config.impersonation_enabled = true
config.on_impersonation_start = lambda do |true_user:, impersonated_user:, controller:|
  controller.session.delete(:cached_root_id)
  AdminAuditLog.record!(actor: true_user, subject: impersonated_user, action: "impersonation.start")
end
config.on_impersonation_stop = lambda do |true_user:, impersonated_user:, controller:|
  controller.session.delete(:cached_root_id)
  AdminAuditLog.record!(actor: true_user, subject: impersonated_user, action: "impersonation.stop")
end
```

`RecordingStudioRootSwitchable::Selection` is stored per actor. The hooks only need to clear a root when the host cached one in the session.

Call `recording_studio_user_impersonation_banner` in the host layout. It renders nothing unless an impersonation is active. Translate `recording_studio_user.admin.impersonation`.

The Users screen search box matches email and profile name, ignoring case. A blank search does not filter.

## 0.56.1

Bump to `0.56.1`. No Users migration.

Forgot password for an active OTP-only account now sends a sign-in code and opens the verify page. After that sign-in, the person lands on the profile password page. Turn on `password_change_enabled` if that page should be available. Translate `recording_studio_user.auth.sign_in_with_sent_code`.

The gem lockfile moves `omniauth` to 2.4.3 (`GHSA-hrv3-7rwv-g99h`). The pin stays `~> 2.1`. Hosts that lock `omniauth` themselves should use 2.4.3 or newer.

## 0.55.0

Bump to `0.55.0`. Require FlatPack `0.5.13` or newer (`flat_pack` >= 0.5.13). Run the Users migrations and migrate:

```bash
bin/rails generate recording_studio_user:migrations
bin/rails db:migrate
```

That adds `phone_country` (string, limit 2), `phone_number` (string), and `show_phone_number` (boolean, default false, null false) on `recording_studio_user_profiles`. The migration does nothing when a column is already there.

`config.profile_phone_enabled` defaults to `false`. Set it to `true` to show the phone field and the visibility switch on Edit Profile. My Profile shows the stored number to the owner. **Hidden** appears when `show_phone_number` is false. `RecordingStudioUser.public_phone_for(profile)` returns the number only when the flag is on and the switch is on.

The profile API payload is how the person appears to others. With the flag on it includes `show_phone_number`, and it includes `phone_number` only when the switch is on. The operations users payload includes `phone_country`, `phone_number`, and `show_phone_number` for site admins even when the switch is off. Profile update accepts those three keys when the flag is on. A blank `phone_number` clears the number and the country. The API schema is built at boot.

`record_profile!(user, first_name:, last_name:)` does not clear a saved number. Pass `phone_number:` (including `""`) to set or clear it. Country codes and dial codes come from `FlatPack::PhoneCountries`. A national leading 0 is dropped, except dial code 39 (Italy and Vatican), which keeps it. A pasted `+` number is matched to the selected country's dial code.

Translate `recording_studio_user.profile.phone_number`, `recording_studio_user.profile.show_phone_number`, `recording_studio_user.profile.phone_hidden`, `recording_studio_user.profile.errors.phone_number`, and `recording_studio_user.profile.errors.phone_country`.

## 0.54.0

Bump to `0.54.0`. Run the Users migrations and migrate:

```bash
bin/rails generate recording_studio_user:migrations
bin/rails db:migrate
```

That adds a nullable `invited_at` datetime on `users`. The migration does nothing when the column is already there.

A site admin sees **Invite user** on the Users screen. The form needs `otp_enabled` and `otp_login_enabled`. It does not need public OTP registration. The email links to sign-in with the address filled in. The account stays unconfirmed until that person enters a one-time code. `cleanup_otp` keeps a resent invite for `unconfirmed_user_retention` from `invited_at`.

Translate `recording_studio_user.admin.invites` and `recording_studio_user.invite`.

## 0.52.0

Bump to `0.52.0`. Run the Users migrations and migrate:

```bash
bin/rails generate recording_studio_user:migrations
bin/rails db:migrate
```

That adds a nullable `description` text column on `recording_studio_user_profiles`. The migration does nothing when the column is already there. Existing profiles stay without a bio until someone edits the field.

Edit Profile has **About you** after Last name (max 500 characters). My Profile prints that text on the card when it is present. Line breaks stay. HTML is escaped. A blank bio is omitted.

`record_profile!(user, first_name:, last_name:)` does not clear `description`. Submit `description:` (including `""`) to set or clear it. Signup `pending_profile_attributes` and the API/MCP profile schemas do not include this field.

Translate `recording_studio_user.profile.description`, `recording_studio_user.profile.description_placeholder`, `recording_studio_user.profile.subtitle`, and `recording_studio_user.profile.subtitle_with_language`.

## 0.51.0

Bump to `0.51.0`. There is no migration. Sign-in, stored accounts, and the challenges table stay as they are.

`config.password_change_enabled` defaults to `false`, the same way `email_change_enabled` and `otp_enabled` do. Set `config.password_change_enabled = true` to opt in. While it is false, **Change password** and **Set password** are not in the page nav. `GET` and `POST` `/profile/password`, `/profile/password/verify`, and `/profile/password/resend`, plus `GET`, `POST`, and `PATCH` `/profile/password/new`, respond with 404 before sign-in, a one-time code, or a password write.

When it is true, the profile page nav includes **Change password** for an account that already has `encrypted_password`, and **Set password** when that column is blank. The actor must be able to edit the profile. The item opens `/profile/password`. **Send code** emails a six-digit code to the current address and opens `/profile/password/verify`. The code is a `password_change` challenge. The plaintext code is not stored. That screen asks for the code only. **Continue** verifies it. **Resend code** is a text link under the code field and still posts to `/profile/password/resend`.

A verified code is consumed and opens a 10-minute session grant bound to that user and that challenge. `/profile/password/new` requires the grant, profile edit access, and a `password_change` challenge for that user that was consumed in the last 10 minutes and has no `verified_at`. A missing, expired, or other-user grant returns to `/profile/password`. The password screen asks for the new password, and for confirmation when `require_password_confirmation` is on. A blank, short, long, or mismatched password re-renders the screen and keeps the grant.

Saving the password runs in `current_user.with_lock`, sets `verified_at` on that challenge, and clears the grant before the response. A replayed session cookie with the same challenge cannot save again. The challenge row stays. `OtpRateLimiter` counts cache keys (`recording_studio_user:otp:rl`), not challenge rows. `AccountLockout.reset_password!` clears a password pause. `password.changed.recording_studio_user` is published after commit with `user_id` and `action` (`:changed` or `:set`). The account email gets a notice. This session stays signed in. Other sessions stop working because the password salt changed.

An account created with OTP keeps `registered_with` as `otp`. After a password is set, password sign-in and password reset accept that password. An OTP account with a blank password still cannot sign in or reset with a password.

The screen works with OAuth on or off, and with `otp_enabled` on or off. It still needs the challenges table.

Translate `recording_studio_user.profile.change_password`, `recording_studio_user.profile.set_password`, the `recording_studio_user.profile.password_change` keys, `recording_studio_user.profile.password_changed`, `recording_studio_user.otp.password_change_heading`, and `recording_studio_user.otp.password_change_intro`.

## 0.50.0

Bump to `0.50.0`. Run the Users migrations and migrate:

```bash
bin/rails generate recording_studio_user:migrations
bin/rails db:migrate
```

That adds a nullable `target_email` string on `recording_studio_user_otp_challenges`. The migration does nothing when the column is already there. A fresh install also gets the column from `create_recording_studio_user_otp_challenges`. There is no users table change. Sign-in and stored passwords stay as they are.

`config.email_change_enabled` defaults to `false`, the same way `otp_enabled` does. Set `config.email_change_enabled = true` after this migration to opt in. While it is false, **Change email** is not in the page nav and `/profile/email`, `/profile/email/verify`, and `/profile/email/resend` respond with 404. Those requests do not check a password, send a code, or change `email`. Edit Profile still shows the current address in a disabled field below Last name.

When `config.email_change_enabled` is true, the profile page nav includes **Change email** for an actor who can edit the profile. That item opens the change-email screen under the profile path (`/profile/email`, then `/profile/email/verify`). Edit Profile shows the current email in a disabled field below Last name and above Time zone. Updating the profile does not change `email`. A password account enters the current password. An account with no password does not see that field. The code goes to the new address. A duplicate address is a validation error: "That email is already in use". When the code is verified, `users.email` updates. Devise `:reconfirmable` does not park it on `unconfirmed_email`, because the gem calls `skip_reconfirmation!` when the user model has that method. The previous address gets a notice. `email.changed.recording_studio_user` is published after commit with `user_id`, `previous_email`, and `email`. Connected sign-in methods stay linked by `user_id`.

Once enabled, the screen works with OAuth on or off, and with `otp_enabled` on or off. It still needs the challenges table.

Translate `recording_studio_user.profile.email`, `recording_studio_user.profile.change_email`, the `recording_studio_user.profile.email_change` keys, `recording_studio_user.profile.email_changed`, `recording_studio_user.otp.email_change_heading`, and `recording_studio_user.otp.email_change_intro`.

## 0.49.0

Bump to `0.49.0`. No Users table migration. Sign-in, sessions, and stored accounts stay as they are.

This version needs `recording_studio_attachable` >= 0.46.0 and `flat_pack` >= 0.5.7. Copy the Attachable slot migration and migrate before booting:

```bash
bin/rails recording_studio_attachable:install:migrations
bin/rails db:migrate
```

That adds a nullable `slot` column on `recording_studio_attachable_attachments`. Rows saved before 0.46 stay `slot: nil`. The same task also copies any other Attachable migrations that are not in the app yet, including `rights_confirmed_at` and `rights_confirmed_by` when those columns are missing.

Profile now has two image slots, `avatar` and `background`. Each holds one image (`image/*`). `attach_profile_image!`, `replace_profile_image!`, `assign_profile_image!`, and `remove_profile_image!` still manage the photo. The cover uses `attach_profile_background_image!`, `replace_profile_background_image!`, `assign_profile_background_image!`, `remove_profile_background_image!`, and `profile_background_image_recording_for`. A cover upload does not replace the photo.

Reading the photo uses the `avatar` slot, then a legacy image whose slot is still blank. Replacing or removing that legacy image records it on the `avatar` slot and keeps the same attachment recording. The cover does not use that fallback.

Edit Profile accepts `profile_background_image[signed_blob_id]`, `profile_background_image[file]`, and `profile_background_image[remove]` with the same owner check and blob checks as the photo. Direct upload URLs include `slot=avatar` or `slot=background`. A blob issued for one slot is rejected for the other.

Profile show is a centered card. `card.cover` is the uploaded background, or Cover's neutral banner when none is set. The circular photo sits in the cover's overlap, centered, straddling the banner. The avatar is `rounded-full` with the tooltip off, so the cover ring is a circle. Name, email, time zone, and language are centered underneath and stay visible. Photo and cover URLs use a resized variant when libvips loads, and the original file when it does not. Boot does not require libvips.

Auth screens still store a safe `return_to` in the session. They remove that parameter before the response, so FlatPack 0.5's redirect middleware does not copy it onto the next auth URL. The email step, the code page, and the final landing path stay the same.

## 0.48.0

Bump to `0.48.0`. No Users migration. Sign-in, sessions, and stored accounts stay as they are. Nobody is signed out.

`/users/sign_in` and `/users/sign_up` list each configured OAuth provider as a full-width button. Under that list, **Continue with email**. It goes to `/users/sign_in/email` or `/users/sign_up/email`. That page has the address field and **Continue**. Continue still posts to `/users/sign_in` or `/users/sign_up` and follows `primary_login_type`.

When no OAuth provider is configured, `/users/sign_in` and `/users/sign_up` render the email page. There is no extra step.

`return_to`, `popup`, and a sign-up `variant` are carried onto the email page. `login_title`, `sign_up_variants`, `signup_notice_partials`, and `auth_body_start_partial` still apply on these screens. A sibling that already has an email still posts to `/users/otp/start` or calls `RecordingStudioUser.start_otp_challenge!` and lands on the code page.

`recording_studio_user/omniauth/continue_with_providers` renders the provider buttons only.

A host override of `app/views/recording_studio_user/auth/sessions/new.html.erb` or `registrations/new.html.erb` still replaces the first screen. The address field now lives in `sessions/email.html.erb` and `registrations/email.html.erb`. Update the override, or delete it to use the gem screens. A blank address on continue renders the email template.

Translate `recording_studio_user.auth.continue` (**Continue**) and `recording_studio_user.auth.continue_with_email` (**Continue with email**). The chooser button uses `recording_studio_user.auth.continue_with_email`. Address fields keep `recording_studio_user.auth.email` (**Email**).

Signup notices render centered. A host override of `recording_studio_user/auth/_signup_notices` should keep that alignment.

## 0.47.5

Bump to `0.47.5`. No Users migration. Sign-in, sessions, accounts, and stored rows do not change.

Profile show, profile edit, sign-in methods, and the sign-in code page no longer render a close X. The gem does not add a home or close link. Add one in the host layout if you want it.

Profile edit and sign-in methods still show Back to My Profile. That link uses `flat_pack_page_nav` and `with_back`. **Edit** and **Sign-in methods** stay on `register_page_nav`.

`recording_studio_user.profile.close` is gone. Change a host override that still references that key.

## 0.47.4

Bump to `0.47.4`. No Users migration.

Sign-in codes in HTML and text email are six digits with no dash (`333333`). A pasted `333-333` still verifies.

The dummy lockfile moves `addressable` to 2.10.0. This gem does not pin `addressable`. Hosts that lock `addressable` 2.9.x should bump independently.

## 0.47.3

Bump to `0.47.3`. No Users migration.

Edit Profile posts the photo as `profile_image[file]` on a multipart form and attaches it to the current Profile recording. A content type or size rejection stays on the edit screen with the error. `profile_image[signed_blob_id]` still assigns a direct upload.

## 0.47.2

Bump to `0.47.2`. No Users migration. Names are unchanged.

`profile_for`, `profile_recording_for`, and `display_name_for` remember the kept Profile recording for each user until the request ends. The next request starts empty. A record, revise, or revert in the same request drops that user's entry so the next read loads the current snapshot. This is request memory. It does not use `Rails.cache` or Valkey.

## 0.47.1

Bump to `0.47.1`. No Users migration. Users list/create/show/update stay operations-only.

`profile_show` and `profile_update` register on the public API as well as operations. Public callers may only show and update the profile for `AccessGrant#owner`. Operations still needs AdminRoot `:view` / `:edit`. Email updates still return `422`.

## 0.47.0

Bump to `0.47.0`. There is no Users migration.

Drain queued OTP, sign-in-link, and notify jobs before deploying. A queued job from 0.46 still carries the old payload.

Configure ActionMailer, including a from address. Set `RecordingStudioUser.config.mail_from`, or set the host mailer default (`ApplicationMailer.default[:from]`, then `ActionMailer::Base.default[:from]`).

OTP push is gone. `otp_login_channels` and `otp_registration_channels` are gone. Delete those assignments. Codes and sign-in links are `RecordingStudioUser::AuthMailer`.

`otp.delivery_queued.recording_studio_user` is now `otp.delivered.recording_studio_user`. It fires when the message is sent, including after the signup hold.

Lockout notices need `recording_studio_notifications` >= 0.25.0, installed together. Notifications stays optional. Without it, codes and sign-in links still email, and lockout emails are skipped.

Preference rows for `registration_otp`, `login_otp`, `sign_in_link`, and `sign_in_lockout` are unused. Leave them, or remove them in the host app. This release does not delete them.

Sign-in, sessions, and stored user rows do not change. The sign-in link table still stores only the digest. A person can type the code with or without the dash shown in the email.

The app name in the subject and sign-off is the host Rails application module name (`Rails.application.class.module_parent_name`). There is no separate Users setting for it.

HTML auth mail is a white column with no card border. Flatpack `EmailCard` always draws a border, so these templates do not use it. The code sits in a shaded box. Flatpack has no code-box component, so that cell uses inline styles and Flatpack color tokens (`--surface-muted-background-color`, `--surface-content-color`) with the default theme hex as a fallback. Mail clients cannot load the app stylesheet. The sign-in link uses Flatpack `EmailButton`. HTML does not repeat the URL under the button. The plain-text version uses that URL in place of the button. Replace a host override of those templates if you copied an older version.

Translate `otp.sign_in_heading`, `otp.confirm_heading`, `otp.greeting`, `otp.registration_intro`, `otp.login_intro`, `otp.expires_in_minutes`, `otp.unrequested`, `auth.sign_in_link.intro`, `auth.sign_in_link.button`, and `auth.sign_in_link.expires_in_minutes`. `otp.sign_off`, `otp.registration_body`, `otp.login_body`, `otp.verify_your_email`, and `auth.sign_in_link.title` and `body` are not used.

Update the host app's `rack` to 3.2.9 or newer. `CVE-2026-142590`, `CVE-2026-142594`, and `GHSA-58mf-c3jj-277p` also apply to main at `rack` 3.2.8. This gem does not pin `rack`.

## 0.46.1

Bump to `0.46.1`. No Users migration. Authorization is unchanged.

Operations adds `GET users/:id/profile` and `PATCH users/:id/profile` (`profile_show`, `profile_update`). Those return name, email, and avatar. `users_show` and `users_update` stay as they are. Named MCP tools `profile_show` and `profile_update` register when MCP is loaded.

## 0.46.0

Bump Users and Notifications together. Users 0.46.0 calls Notifications 0.23.0 or newer with `title_key`, `body_key`, and `params`. There is no Users migration.

Run Notifications migration `20261203010000` before you boot this version. It deletes every notification, delivery, and reply row, then replaces `title` and `body` with `title_key`, `body_key`, and `params`. The migration cannot be reversed. Preference rows stay.

Sign-in, sessions, and stored user rows stay as they are. OTP codes stay off the notification row. A sign-in link keeps its URL only until the email send finishes.

## 0.45.0

Bump to `0.45.0`. Run `bin/rails generate recording_studio_user:migrations` and `bin/rails db:migrate`. That adds nullable jsonb `users.pending_profile_attributes`. No other Users table changes.

`RecordingStudioUser.access_eligible?` is true for a confirmed user and for every actor that is not the configured user class. The engine installs it as `RecordingStudioAccessible.configuration.access_actor_eligible` unless the host already assigned that hook. A later `config.after_initialize` assignment replaces it. Requires `recording_studio_accessible` `>= 0.64.0`.

`create_user!(confirm: false)` and public password sign-up store the profile fields on the user and create the Profile plus the owner grant only after the email code confirms the account. `confirm: true` still creates the Profile immediately. An unconfirmed user gets no grant, access request, invitation acceptance, or owner bootstrap. An invite to that email is an email invitation.

## 0.44.0

Bump to `0.44.0`. No Users migration. Authorization is unchanged. The Users admin screen date range defaults to Last 4 weeks (28 days ending today) when `start_date` and `end_date` are missing or blank. Pass those params, or `date_range_preset`, to choose another range.

## 0.43.2

Bump to `0.43.2`. No Users migration. Authorization is unchanged. `McpCopy.tool_names(api: :operations)` now matches the metrics that actually registered. When the users table or `confirmed_at` is missing, the list omits `users-confirmation`. Hosts that splat that list on an operations MCP server do not need a code change.

## 0.43.1

Bump to `0.43.1`. No Users migration. Authorization is unchanged (`AdminRoot` `:view` / `:edit` via Accessible). MCP metric and users CRUD tool descriptions no longer mention view or edit access. Use the MCP Access line for that. OpenAPI still names view or edit access to the admin area.

## 0.43.0

Bump to `0.43.0`. No Users migration. Sign-in, sessions, OAuth, one-time codes, and stored user data stay as they are. Tool names stay `users-total`, `users-signups`, `users-total_over_time`, `users-by_method`, `users-confirmation`, and `otp_challenges-failed_over_time`.

This gem does not depend on MCP. Hosts that skip MCP keep the UI and API only.

On a named MCP operations server, include every Users metric tool:

```ruby
include_tools *RecordingStudioUser::McpCopy.tool_names(api: :operations)
```

Featured In currently hardcodes `users-total` and `users-signups`. Switch to that splat so the other four metric tools are included. Named endpoint tools (`users`, `users_create`, `users_show`, `users_update`) register when MCP is loaded. Include those names if the host wants the operations users CRUD tools.

Endpoint MCP titles and descriptions live in `RecordingStudioUser::McpCopy`. Metric MCP wording is the catalog title and description (MCP has no metric-copy overlay). API OpenAPI stays plain and names view or edit access to the admin area.

## 0.42.0

Bump to `0.42.0`. No Users migration. Sign-in, sessions, OAuth, one-time codes, and stored user data stay as they are. The default sign-up page still says **Sign up**.

To give one sign-up link its own title, register a name and point it at i18n keys.

```ruby
RecordingStudioUser.configure do |config|
  config.sign_up_variants = {
    trial: {
      title: "my_app.signup.trial.title",
      subtitle: "my_app.signup.trial.subtitle"
    }
  }
end
```

`subtitle` is optional. Translate the keys in each locale you offer. Then build the link with `variant:`.

```ruby
recording_studio_user_sign_up_path(variant: :trial, return_to: "/billing", popup: true)
RecordingStudioUser.auth_url_for(:sign_up, variant: :trial, return_to: "/billing")
```

The page only uses names you registered. An unknown name, a missing translation, or other text in the query keeps the default title and shows no subtitle. It does not print the key. A failed email submit on that page keeps the title. The link from sign-up to sign-in does not include `variant`.

## 0.41.0

Bump to `0.41.0`. No Users migration.

Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.

flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.

Hosts that mount Recording Studio API need `config/recording_studio_api.yml`. A missing or invalid file raises while the API engine loads. `timeout: 5` matches the API default.

Hosts on notifications `0.21.0` need that gem's inbox-index and inbound-reply migrations. Hosts on API `1.21.2` need the API client `owner` columns.

Development pins move to Recording Studio `v7.8.0`, FlatPack `v0.2.0`, Accessible `v0.58.0`, Admin `v2.20.0`, API `v1.21.2`, Attachable `v0.34.0`, Cache `v0.8.0`, Icons `v0.5.0`, Logs `v0.9.0`, Metrics `v0.10.0`, Moveable `v6.1.0`, and Trashable `v1.3.0`. The dummy app also pins notifications `v0.21.0`, Publishable `v1.5.0`, and Root Switchable `v0.17.0`.

## 0.40.0

Bump to `0.40.0`. No Users migration. No host gem pin changes. Password sign-in, OAuth, the existing code screens, and the paused-code sign-in link stay as they are. A successful code still rotates the session.

`RecordingStudioUser.code_sign_in_url(user:, return_to:, expires_in: 30.days, title: nil, reason: nil)` returns a link for one confirmed person. `code_sign_in_path` is the same link without a host. Put it in mail. The link does not sign anyone in. It starts the usual login code for that person.

```ruby
RecordingStudioUser.code_sign_in_url(
  user: user,
  return_to: "/notifications/settings",
  title: "notifications.mail.settings_title",
  reason: "notifications.mail.settings_reason"
)
```

`title` and `reason` are i18n keys stored in the signed message. On this path the code screen uses the translated title, then "We just sent a code to" the masked address, then the translated reason. A missing key uses "Enter your code" and leaves the reason off. It does not render the key. The normal sign-in screen still says a code was sent if an eligible account exists.

`return_to` must be a relative path on this host. An absolute or external value is dropped. After a correct code, `config.after_auth_path` still wins. When that setting is nil, the person lands on `return_to` or the host root.

The signed message uses purpose `recording_studio_user/code_sign_in`. It is bound to the user id, the normalized email, the safe return path, `authenticatable_salt` when the user has one, and the `title` and `reason` keys. Changing the email, the password, or those keys voids older links. There is no new table.

Set the mailer host in `default_url_options` before you generate the URL. Login codes must be on. A person who is not confirmed, or a host with login codes off, is sent to the normal sign-in screen. The notice does not say whether the account exists.

## 0.39.0

Bump to `0.39.0`. No Users migration. Sign-in, session rotation, password confirmation, and stored user rows stay the same.

`complete_email_proof!` now emits `registration.completed.recording_studio_user` with `method: :otp` when it confirms an account that was not confirmed yet. `after_registration` hooks run for that signup, including sibling-gem email-proof signups. A hook written as `->(user:, method:)` still runs. Declare `source:` to read a signup source.

Pass `session:` so a source stored with `remember_signup_source!` or `start_otp_challenge!` is copied onto the event and then removed from the session. Without `session:`, the payload is `{ user_id:, method: :otp }` and no session is read or cleared. An already confirmed account does not emit the event. `otp.email_proof_completed.recording_studio_user` still fires.

## 0.38.0

Bump to `0.38.0`. No Users migration. Sign-in and stored user rows stay the same.

A sibling gem can pass an opaque signup `source` from server-side Ruby. The registration event includes `source:` only when that call stored one. Password confirmation, a new OAuth user, and OTP registration read it. The value is removed from the session when the event is emitted. It is not saved on the user or the one-time code.

```ruby
RecordingStudioUser.remember_signup_source!(
  request: request,
  source: { kind: "press_contact", recording_id: recording.id }
)
```

`start_otp_challenge!` takes the same `source:` keyword when that gem already has the email. Do not send `source` as a form field or a query param. Those values are ignored.

A host that calls `complete_registration!` itself must pass `session:`. That keyword carries the stored source onto the event.

`source` must be a Hash with at most 8 keys. Keys match `[a-z_][a-z0-9_]{0,39}`. Values are a string of at most 255 characters, a symbol, an integer, `true`, `false`, or `nil`. Anything else raises `ArgumentError`.

Hooks written as `->(user:, method:)` stay valid. Declare `source: nil` to receive the hash. With no source, the event payload is still `{ user_id:, method: }`.

If `source` includes a recording id, treat that id as a hint. Check access with Recording Studio Accessible before you show the recording.

## 0.37.0

Bump to `0.37.0`. No Users migration.

`config.after_auth_path` (default `nil`) is where people land after sign-in or sign-up. Password, OAuth, one-time code, and the sign-in link all use it. Return a path to redirect there. Return nil, or leave the setting nil, to keep the stored return path or the host root.

```ruby
config.after_auth_path = ->(controller:, user:) {
  RecordingStudioTermsAndConditions::Gate.after_auth_path(controller, user)
}
```

`Gate.after_auth_path` returns nil when that person has no pending terms. Set the callable in the host initializer.

## 0.36.0

Bump to `0.36.0`. No Users migration.

`config.signup_notice_partials` (default `[]`) is a list of partial paths rendered next to the submit button on signup and other unsigned auth forms. An empty list renders nothing. The path style matches `auth_body_start_partial`.

Users no longer calls Terms and Conditions, shows a terms checkbox, or reads `accept_terms`. Record acceptance from `after_registration` with `user:` and `method:` (`:password`, `:oauth`, or `:otp`). The registration event is unchanged.

```ruby
config.signup_notice_partials = ["shared/signup_notice"]
config.after_registration ->(user:, method:) { }
```

## 0.30.0

Bump to `0.30.0`. No Users migration.

This release requires Recording Studio `>= 7.0`, `< 8.0`. `root_recording_for` only finds a root and returns nil when there is none. Create one with `RecordingStudio.create_root_recording!`.

`RecordingStudioUser.people_root` still returns the shared People root. It finds that root, and creates it when the find returns nil. A unique-index race returns the root that won. Pass `actor:` when the caller has an actor and `Current.actor` is empty.

Users metrics and the operations users API call `RecordingStudioAccessible.admin?`. Set `RecordingStudioAccessible.configuration.admin_root_resolver` to the kept admin root. This gem no longer reads `RecordingStudioAdmin.configuration.site_admin_recording_resolver`. Requires Accessible `>= 0.43.1`, `< 1` and Admin `>= 2.16.0`, `< 3`.

## 0.29.0

Bump to `0.29.0`. No Users migration.

Password sign-in and password reset are limited on `Rails.cache` with `RecordingStudioCache::RateLimiter`. Sign-in allows 5 per email and 10 per IP in 3 minutes. Reset allows 3 per email and 10 per IP in 15 minutes. The email key is the HMAC of the normalized address. A block on one key does not count the other. Use Redis or Memcached. A memory store or a null store logs a warning at boot and cannot enforce the limits across processes.

A sign-in over the limit shows `email_or_password_mismatch`. A reset over the limit shows the same send-instructions notice as a normal reset and does not send another email. That notice is the same for a known address, an unknown address, and an OTP-only account. `Devise.paranoid` does not change it.

`minimum_password_length` defaults to 12. `ProfiledUser` enforces it even when the host Devise range starts lower. Set the host Devise minimum to the same number. The dummy app uses `12..128`. Dummy seed accounts use `Password123!`.

```ruby
config.password_sign_in_email_limit = 5
config.password_sign_in_ip_limit = 10
config.password_sign_in_period = 3.minutes
config.password_reset_email_limit = 3
config.password_reset_ip_limit = 10
config.password_reset_period = 15.minutes
config.minimum_password_length = 12
```

## 0.28.1

Bump to `0.28.1`. No Users migration.

Inline verify now returns a fresh CSRF token because sign-in rotates the session. Read `csrf_param` and `csrf_token` from the JSON body, or from `detail` on `recording_studio_user:signed_in`. The inline script updates `csrf-param` and `csrf-token` meta tags when they are already on the page. A foreign `Origin` is still 403. No CORS header is added.

A new address in the inline box must tick `accept_terms=1` when Terms and Conditions has pending live terms for signup. The box shows the same terms links as the signup continue notice. Unticked, the account is not finished and nothing is accepted. A ticked box records source `checkbox`. An existing sign-in does not show the box. The full-page code step still shows the continue notice and records `continue_notice`.

`return_to` keeps a query or fragment that contains `//`, `:`, or `@`, so a base64 token in the query is not dropped. The path is still checked for a scheme, a host, `//`, a backslash, `@`, whitespace, and control characters. The query and fragment still reject a backslash, control characters, whitespace, and unicode slashes. Prefer a url-safe token.

## 0.28.0

Bump to `0.28.0`. No Users migration.

`return_to` is an optional relative path on the auth screens. Invalid values are ignored, and the person lands on the same default page as before. OTP, account creation, signup terms, confirmations, and rate limits stay behind the host flags.

```ruby
recording_studio_user_sign_in_path(return_to: "/messages/42/join")
recording_studio_user_sign_up_path(return_to: "/messages/42/join", popup: true)
RecordingStudioUser.auth_url_for(:sign_in, return_to: "/messages/42/join")
```

Put a signed, purpose-scoped token in that path. About 15 minutes is a good lifetime. When the person comes back, check authorization again and finish the action with an idempotent POST. Do not finish it on GET. Users does not add a callback into the caller.

`popup=1` is for a new window. Auth responses send `X-Frame-Options: DENY` and `frame-ancestors 'none'`. After sign-in the window posts `{ type: "recording_studio_user:signed_in" }` to the opener origin, then closes. The origin is this host unless you add others:

```ruby
config.popup_opener_origins = ["https://embed.example"]
```

The post never uses `*`. A host that framed the sign-in page should open that window instead.

A caller that already has an email can skip the email screen. POST `email`, `return_to`, and optional `popup=1` to `recording_studio_user_otp_start_path` (CSRF token required). A host controller can call `RecordingStudioUser.start_otp_challenge!(request:, email:, return_to:, popup:)` and then redirect to `recording_studio_user_otp_challenge_path`. The email is not accepted on GET. Login codes and new accounts still follow `otp_login_enabled?` and `otp_registration_enabled?`. Signup terms still apply to a new account. The page the person sees is the same when the address is new, known, or not allowed a code.

A sibling gem on this same host can keep its own modal open. Render `RecordingStudioUser::OtpCodeForm.new(masked_email:)` inside that modal. Pass `title:` to put a heading above the hint, and leave the modal title blank so the close control sits alone. The partial is `recording_studio_user/otp/inline_code_form`. It shows the masked address, the code field, Continue, and text links for resend and a different email. Resend is still a POST. No logo and no page layout.

The same three POSTs answer in place when the request asks:

- `Turbo-Frame: recording_studio_user_otp_inline` returns that frame. Errors, the resend notice, and success swap inside it. Success dispatches `recording_studio_user:signed_in` on `document` with `{ return_to }`.
- `Accept: application/json` returns `{ "ok": true }` from start and resend, and `{ "ok": true, "return_to": "/your/path" }` from a valid code. Failures use the same status codes as the full page.

A normal form POST, with neither of those, still redirects to the code page and then to `return_to`. A request whose `Origin` is not this host gets 403. The answers do not send `Access-Control-Allow-Origin`. Auth responses stay frame-denied. Rate limits, the identical notice for a known or unknown address, and the one registration event are unchanged.

## 0.27.3

Bump to `0.27.3`. No Users migration.

Operations list users (`GET` users) now declares `page` and `per_page` on
the endpoint `input_contract`. MCP and OpenAPI show those optional fields.
Paging behavior is unchanged (default 50, max 100). Extra query keys are
ignored. A non-integer `page` still falls back to page 1.

## 0.27.2

Bump to `0.27.2`. No Users migration.

Operations OTP create (`POST` users with no password) now applies
profile fields with `record_profile!`. `create_unconfirmed_user!` is
unchanged. Email-only OTP create still records no Profile.

## 0.27.1

Bump to `0.27.1`. No Users migration.

Password sign-in, password reset, and OTP login requests show the same
message for an unknown address, a password account, and an OTP-only account.
This is not timing-equivalent: password sign-in still runs bcrypt only for
existing password accounts. Sign-in always uses
`email_or_password_mismatch`. Reset uses Devise's send-instructions notice
(or the paranoid notice when `Devise.paranoid` is true) and does not email
OTP-only or unknown addresses. Password sign-up with an existing email uses
`signup_did_not_save` instead of `email_taken`; it still returns an error for
that address. New password accounts still sign in immediately, so this is
not a fully silent confirmable flow.

OmniAuth sign-in now rotates the session before `sign_in`, matching password
and OTP. `otp_account_password`, `otp_account_reset`, and `email_taken`
remain as unused public keys. This release does not add lockout or
rate limiting for password sign-in.

Development pins: Accessible `v0.24.1`, Logs `v0.7.3`, Trashable `v0.12.2`,
dummy Root Switchable `v0.11.4`. Admin, dummy Cache, dummy API, and
`view_component` stay put.

## 0.27.0

Bump to `0.27.0`. No Users migration.

Signed-out auth screens (sign in, sign up, password reset, resend
confirmation, and OTP steps) use `recording_studio_layout` like the rest of
Users. They no longer ship `layouts/recording_studio_user/auth`. The
`_shell` partial is an in-page content wrapper on Default Layout: centered
`max-w-sm` column, site logo above a centered heading, no Back/Close
chevrons on those screens.

Delete a host copy of `app/views/layouts/recording_studio_user/auth.html.erb`
if you only kept it for centering. Do not copy `_shell` unless you are
replacing the in-page wrapper. Set `RecordingStudioUser.configuration.layout`
or `RecordingStudio.configure { |c| c.layout = ... }` when the host layout
should differ from `RecordingStudio::DEFAULT_LAYOUT`. Confirmations and
passwords inherit from Devise, so they call `recording_studio_layout` on
those controllers. Do not add `layout "recording_studio/default_layout"`.

`config.auth_body_start_partial` and `content_for :recording_studio_user_auth_body_start`
still render, now at the start of the page body inside the default layout,
not as the first child of `<body>`. Flash notice and alert come from the
default layout. Auth views no longer paint those alerts themselves.

Auth screens do not set `content_for :title`, so Default Layout does not
draw a second heading above the logo. The visible heading is `PageTitle`
`variant: :h2` in `_shell`. The document title is set from `:head`.

## 0.26.6

Bump to `0.26.6`. No Users migration.

This is a public gemspec change. `recording_studio_cache` is now
`>= 0.5, < 1`. Hosts can resolve Cache 0.6.x, which needs Recording
Studio 6.1+. Development pins Recording Studio `v6.3.0`, FlatPack
`v0.1.341`, Accessible `v0.24.0`, root Cache `v0.6.2`, Logs `v0.7.2`,
Metrics `v0.7.2`. Admin stays `v2.7.0`. Dummy stays on Cache `v0.5.1`
and Site Settings `v0.2.1`. Dummy also pins Notifications `v0.14.7`,
Notifications Email `v0.5.1`, TnC `v0.14.2`, Publishable `v0.13.0`,
Root Switchable `v0.11.3`, API `v0.17.1`, Oauth `v0.21.0`, MCP
`v0.23.2`. API `v0.18.1` does not resolve with Oauth or MCP. Hosts that
copy dummy Notifications schema need the inbox column and the email
suppressions table. Root Switchable 0.11+ rejects `:application_layout`;
dummy sets `layout` to `"recording_studio/default_layout"`.

## 0.26.5

Bump to `0.26.5`. No Users migration.

This release only refreshes development pins: root Gemfile Recording Studio
`v6.3.0` and Cache `v0.6.0`. Dummy stays on core `v6.1.0` and Cache
`v0.5.1`. FlatPack stays on `v0.1.329`. The public
`recording_studio_cache` requirement is unchanged (`~> 0.5`).

## 0.26.4

Bump to `0.26.4`. No Users migration.

Hosts must stay on FlatPack >= 0.1.328. Dummy and development Gemfiles pin
tag `v0.1.329`. Continue-with provider logos still pass a trusted inline SVG
string on `FlatPack::Button` `icon:`. Users does not prepend Button.

## 0.26.3

Bump to `0.26.3`. No Users migration.

Hosts must be on FlatPack >= 0.1.328. That release accepts a trusted
inline SVG string on `FlatPack::Button` `icon:` (starts with `<svg`),
sized like a Heroicon. Users no longer prepends Button for Continue-with
provider logos. Pin the host Gemfile to FlatPack commit
`d1206e7c515bff9c25c01a2f5c6399d208ba667e` (version 0.1.328) or a later
tag that includes it.

## 0.26.2

Bump to `0.26.2`. No Users migration. No host code changes.

`replace_profile_image!` authorizes Attachable `:upload` when it issues a
replacement blob (`ProfileImage::Blobs`). Edit Profile does not also call
`authorize_provider_upload!`. `create_user!` still bootstraps `:admin` on
the owner's Profile, which includes upload. An actor without an access row
on that Profile is forbidden.

Auth footers, profile identity, and sign-in method labels use Flatpack
components. The OTP code page still draws the code in large monospace,
select-all text. Override those views if you copied the old markup.

## 0.26.1

Bump to `0.26.1`. No Users migration. No host code changes.

The packaged gem no longer includes leftover gem-template generator files or
the example `gem_template_pages` migration.

## 0.26.0

Bump to `0.26.0`. No Users migration.

Require Recording Studio >= 6.1.0, FlatPack >= 0.1.320, and ViewComponent >= 4.14, < 5. Pin the host Gemfile to Recording Studio `v6.1.0`. FlatPack `0.1.324` is commit `d005941bf5a09a51582d5b7418fe5486738474eb`. `FlatPack::ImageInput::Component` shipped in 0.1.320.

Edit Profile draws that component at `size: :"2xl"` and `shape: :circle`. The form direct-uploads through Attachable, then **Update profile** calls `assign_profile_image!(user, signed_blob_id:, actor:)`. Clearing a saved photo posts `profile_image[remove]=1` and calls `remove_profile_image!`. The submit row uses `pt-4`.

`RecordingStudioUser.configuration.layout` defaults to `nil`. `nil` uses `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`. A String names a layout. `false` renders with no layout. A callable must be `call(controller:)` and return one of those values. Invalid values raise `ArgumentError` at assignment.

Users controllers call `recording_studio_layout`. Do not set `layout "recording_studio/default_layout"` on those controllers. Signed-out auth screens use the same resolver. See **Unreleased**.

On profile show, profile edit, the OTP code page, and sign-in methods:

1. Set `content_for :title`. Set `content_for :subtitle` only when the page has one.
2. Call `flat_pack_page_nav(round: true, style: :default, back_href:, back_tooltip:, anchor_href:, anchor_tooltip:)` for Back and Close.
3. Call `register_page_nav("Label", path, role: :primary)` for right-hand actions. `role` is `:primary`, `:secondary`, or `:destructive`.
4. Pass `shadow: :md` on cards that used to pass `style: :elevated`.

The default layout draws one `<h1>` from `:title`. Do not also render `FlatPack::PageTitle` in the view body.

Load `flat_pack/variables`, `flat_pack/application`, and `flat_pack/rich_text` before the Tailwind stylesheet.

Drop `RecordingStudioAttachable::Library` and `RecordingStudioAttachable::Placement` from `config.recordable_types`. Attachable 0.22 declares `RecordingStudioAttachable::Attachment` only.

If a sibling engine still `include`s `RecordingStudio::UsesDefaultLayout`, define that module in a host initializer before the engine boots. The module sets `layout "recording_studio/default_layout"` and includes `RecordingStudio::LayoutHelper`.

Notifications `0.7` and Root Switchable `0.9` still pass removed FlatPack keywords (`anchor_href`, `anchor_label`, `style:` on cards). The dummy translates those in `test/dummy/config/initializers/flat_pack_legacy_components.rb` until those gems move to `flat_pack_page_nav` and `background` / `border` / `shadow`.

## 0.25.1

Bump to `0.25.1`. No migration.

To render the same partial at the start of every unsigned auth `<body>` (sign in, sign up, and the rest) without copying the layout or overriding `auth_site_logo`:

```ruby
config.auth_body_start_partial = "shared/views_tracking"
```

Leave it unset (`nil`) and the auth HTML stays as in `0.25.0`. If a view already filled `content_for :recording_studio_user_auth_body_start`, that markup wins and the partial is not rendered.
