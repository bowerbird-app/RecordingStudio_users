# RecordingStudioUser Reference App

This Rails application demonstrates RecordingStudioUser in a host application.

- Host `User` is the Devise actor (email and password only).
- This gem owns the shared **People** root and **Profile** snapshots (`user_id` on Profile).
- The photo and the cover are Attachable children of the Profile recording (`avatar` and `background` slots). Dummy mounts Attachable and Active Storage.
- Workspace remains the host-owned bucket. Access-controlled reporting on sitewide users is still mounted. Site admins can invite from that screen.
- Dummy mounts Recording Studio API at `/recording_studio_api` with a named `:operations` API. `config/recording_studio_api.yml` is required at boot (`timeout: 5`). Users registers list, show, create, and update on that Admin API (Accessible `:view` / `:edit` on AdminRoot). Public `/api/v1` has no user routes. MCP `v0.58.0` lists the users metrics as tools for an operations client that can view AdminRoot. Oauth appends its migrate path, and dummy removes that path after boot. Two of those versions match existing dummy files, and the metric tools do not read the Oauth tables.
- Login and sign up use the gem auth screens via `recording_studio_user_auth_for :users`. With providers configured, `/users/sign_in` and `/users/sign_up` list those providers, then **Continue with email**. That button opens the address page. Password or a code is the next screen from `primary_login_type`. When Site Settings has a logo on the Admin root, that mark sits above the auth title. Dummy keeps `config.auth_logo` at the default `:square`. Set `:wide` to show the seeded wide logo instead. `doc/review/users_sign_in_wide.png` is that flip. Dummy development credentials keep Google live.
- Dummy pins `recording_studio_site_settings` tag `v0.7.1` and mounts it at `/recording_studio_site_settings`. It registers that recordable. Admin `2.35.0` opens `/admin` on the admin home. Seeds name the site **Studio** and attach square/wide logos from `db/seeds/`.
- Dummy installs released `recording_studio_terms_and_conditions` `v0.36.0` (Publishable `v1.19.0`, Flatpack `v0.5.42`) as an **integration demo only**. Production Users does not depend on TnC. The dummy Gemfile path gem satisfies TnC’s `recording_studio_user >= 0.30.0` requirement. Seeds publish one live Terms record under **My workspace** and write seed receipts for the named accounts. Dummy sets `signup_notice_partials` to `dummy/signup_terms_notice` (`By continuing you agree to the Terms`) and accepts pending terms from `after_registration` with provenance `source: signup`. There is no checkbox.
- Product surfaces (Profile, Attachable leftovers, Root Switchable) and signed-out auth (sign in, sign up, password reset, resend confirmation, OTP steps) use Recording Studio's default layout through `recording_studio_layout`. Auth pages wrap the form in the gem `auth/_shell` content wrapper (centered column, logo above the heading, no Back/Close). Dummy does not own `recording_studio/default_layout`. Core 6.1 sets that theme on `<html>`. `recording_studio/_default_layout_head` repeats the attribute and does not link stylesheets, because the layout renders the hook after Tailwind.
- Home (`/`) and the `/docs/*` debug pages use `layouts/flat_pack_sidebar`: left sidebar with Install, Config, Routes and integrations, diagnostics, Letters, Notifications, Notification settings, Push devices, My profile, and Sign out, plus a top nav with the notification menu and Root Switchable dropdown. Dummy pins `recording_studio_root_switchable` `v0.23.0` for that switcher and Recording Studio core `v7.17.0`. That chrome is for host debugging, not the Profile product UI.
- Dummy mounts `recording_studio_notifications` at `/notifications`, the email channel (no screens), and `recording_studio_notifications_push` at `/notifications/push`. Users registers the lockout notice types and the admin `new_user_registration` notice. Sign-in codes and sign-in links are AuthMailer mail and show up in Letters.
- Development mail goes to Letter Opener Web. Open **Letters** in the sidebar, or visit `/letter_opener`, to read OTP codes and other dummy mail. The inbox is not behind sign-in.
- Profile show sets the heading with `content_for :title`, draws FlatPack's history Back button with `flat_pack_page_nav(round: true, style: :default)` (no Close X), and registers Edit (and Sign-in methods when OmniAuth is configured) with `register_page_nav`. Edit and sign-in methods add Back to My Profile with `flat_pack_page_nav` and `with_back`. The identity card uses `shadow: :md`. There is no Access control, sidebar Sign out, or Root Switchable on those screens. Show keeps one identity Card. A two-column Grid wraps the Card only (desktop width cap). The card is a centered cover: the uploaded background, or Cover's neutral banner, with the circular Avatar overlapping the banner and the name, email, time zone, and language centered underneath. Empty photos show Avatar's person icon. Edit hosts `#profile-photo` (`size: :"2xl"`, circle) and `#profile-background` (`size: :wide`, rounded) as `FlatPack::ImageInput::Component` fields with Attachable direct upload. The submit row uses `pt-4`. Dummy pins FlatPack `v0.5.42` and Attachable `v0.50.0`. Dummy sets `config.profile_phone_enabled = true`, so Edit Profile includes the phone field and the visibility switch. Photo and cover previews use the original file unless libvips is already installed. An `mb-8` wrapper around each image field separates them from First name. Edit puts the form in one cell of a two-column Flatpack Grid (the other cell stays empty) so fields do not stretch full-bleed on a wide screen. Each field is still its own full-width row. Update profile and Cancel are separate Flatpack buttons, not a ButtonGroup.
- Dummy still overrides Attachable's leftover attachment show so that gem's in-view PageNav is not stacked on top of core's. Profile screens do not link there.
- Dummy OmniAuth reads filled `omniauth:` keys from Rails credentials. Encrypted development credentials live in `config/credentials/development.yml.enc` (Google is the active provider slot; Microsoft, Apple, LinkedIn, and Instagram are commented examples). Encrypted test credentials live in `config/credentials/test.yml.enc` so the dummy suite can cover every provider. Those files use the shared RecordingStudio_* development master key — set `RAILS_MASTER_KEY` or write gitignored `config/master.key` / `config/credentials/*.key`. Do not commit key files or mint a per-repo key. Committed values are `dev_placeholder`; put real OAuth secrets locally with `credentials:edit`. If the master key is unset, dummy falls back to the same placeholders so Devise OmniAuth routes still load (Google in development, all five providers in test). The dummy app never sets `OmniAuth.config.test_mode` or `OMNIAUTH_TEST_MODE`.

## Google OAuth in development

The dummy app's live Google client lives in the **BowerBird Dev** GCP project, as the **RecordingStudioUsers** Web application client:

- [OAuth clients in BowerBird Dev](https://console.cloud.google.com/auth/clients?project=key-buttress-507301-d2)
- [RecordingStudioUsers client](https://console.cloud.google.com/auth/clients/332241240783-36h23frfv5ovlnqtkcc3cc1a96afqkji.apps.googleusercontent.com?project=key-buttress-507301-d2)

Authorized redirect URI on that client:

```text
http://localhost:3000/users/auth/google_oauth2/callback
```

Also register `http://127.0.0.1:3000/users/auth/google_oauth2/callback` if you open the dummy as `127.0.0.1`. Google treats `localhost` and `127.0.0.1` as different URIs. After saving the client, wait a few minutes before retrying.

Committed dummy credentials use `dev_placeholder` values under the shared master key. To point development at this client's id and secret (or to add Microsoft, Apple, LinkedIn, or Instagram), set `RAILS_MASTER_KEY` first, then edit:

```bash
cd test/dummy
EDITOR="nano" bin/rails credentials:edit --environment development
```

Uncomment and fill a provider to show its Continue-with button:

```yaml
omniauth:
  google_oauth2:
    client_id: your-google-client-id
    client_secret: your-google-client-secret
  # microsoft_graph:
  #   client_id: your-microsoft-client-id
  #   client_secret: your-microsoft-client-secret
  # apple:
  #   client_id: your-apple-client-id
  #   client_secret: ""
  #   team_id: your-apple-team-id
  #   key_id: your-apple-key-id
  #   pem: |
  #     -----BEGIN PRIVATE KEY-----
  #     ...
  #     -----END PRIVATE KEY-----
  # linkedin:
  #   client_id: your-linkedin-client-id
  #   client_secret: your-linkedin-client-secret
  # instagram:
  #   client_id: your-instagram-client-id
  #   client_secret: your-instagram-client-secret
```

Start the dummy. Continue with Google talks to Google when those credential keys are set.

```bash
cd test/dummy
bin/rails server -b 0.0.0.0 -p 3000
```

## Quick Start

```bash
cd test/dummy
bundle install
bin/rails db:setup
bin/dev
```

Run these commands from the dummy app directory. Sign in through Devise at `/users/sign_in` with one of the seeded accounts, or create one at `/users/sign_up`:

- `admin@admin.com` / `Password123!`: first-owner `:admin` on the Admin root, My workspace, and Client Workspace via `bootstrap_owner_access!`. Avery Admin also has a seeded profile photo. Use this account to test workspace switching and the users report.
- `member@admin.com` / `Password123!`: can sign in but cannot access the Admin root or users report.
- `otp@admin.com`: no password. Sign in with **Email OTP** and read the code in **Letters**. Password accounts never receive login codes, so use this one to test OTP sign-in.

## RecordingStudioUser Routes

- `/recording_studio_users/profile`: the signed-in user's profile. Accessible must grant them a role on that Profile recording. Flash notices come from the default layout, not the show template. The photo is the `avatar` slot and the cover is the `background` slot. Show is a centered card: cover banner, circular Avatar overlapping it, then name, email, time zone, and a saved language (when set). `doc/review/profile-show.png` is desktop; `doc/review/profile-show-mobile.png` is ~390px.
- `/recording_studio_users/profile/edit`: profile editing route. Writes go through `record_profile!`. Language is a select (`:locale` on the extras allowlist, stored in Profile jsonb, no extra column). The blank option is `Default English` (the site default's native name); choosing it unsets the key. Language options follow dummy's `config.i18n.available_locales` (`en` and `fr`). French copy lives in dummy `config/locales/fr.yml`, not the engine. `#profile-photo` is a circular `FlatPack::ImageInput` and `#profile-background` is a wide rounded one. Both direct-upload through Attachable with a slot. Dummy pins Attachable tag `v0.50.0` and Flatpack `v0.5.42`. Dummy switches gem screens with `?locale=fr`, a submitted Language, or a saved profile locale (`dummy_locale` cookie follows the resolved locale). `docs/review/` holds English and French review shots (`en-*.png` / `fr-*.png`) plus the language-field shots.
- `/recording_studio_attachable/attachments/:id`: leftover Attachable record screen if opened directly. Profile does not link here.
- `/recording_studio_users/admin`: authorizes the actor against the Admin root, then opens the users report. A site admin can invite someone from **Invite user**. The table itself does not edit accounts.

Seeded users get Profile snapshots under People. `record_profile!` bootstraps first-owner `:admin` on each Profile recording with `bootstrap_owner_access!`. People itself is not bootstrapped. User is not a recordable.

## Roots And Access

The dummy app has workspace roots and a separate host-owned Admin root. People is a shared root, not an owned workspace. Accessible and Attachable are enabled on Profile and not on People. Profile screens do not grant other actors.
