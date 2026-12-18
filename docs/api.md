# Users JSON API (operations)

How a host, person, or AI agent manages **users** over **Recording Studio API**. Users list, create, show, and update are authenticated and **admin-only**. Own-profile show and update also register on the public API.

Users are Devise actors, not tree recordables. The gem registers named endpoints with `RecordingStudioApi.register_endpoint` on the host’s `:operations` API. The gemspec depends on `recording_studio_api` `>= 1.1`, `< 2.0`. If that constant is missing, Users boots with no JSON user routes.

Users does not pass `User` to `RecordingStudioApi.register_recordable_type_api`. On API 0.11 that call claims the `users` path, so the custom operations endpoints stop running, and the metric executor counts recordings of type `User`. This gem does not create those recordings. `metrics_for("User", api: :operations)` stays empty. The operations users routes stay the custom endpoints.

There is no Users `ApiController`. Create with a password calls `RecordingStudioUser.create_user!`. Create without a password calls `RecordingStudioUser.create_unconfirmed_user!` when `otp_enabled?` is true, and returns `422` `password is required` when it is false. Profile writes on update go through `record_profile!`. List uses `RecordingStudioUser.config.user_class.order(created_at: :desc)`, the same order as the Admin users screen, with `page` / `per_page` offset paging. Access is **Accessible** only.

Do not register users list/create/show/update on the public API (`/recording_studio_api/api/v1`). `profile_show` and `profile_update` register on both `:operations` and `:public`.

## Install (host)

```ruby
gem "recording_studio_api", github: "bowerbird-app/RecordingStudio_api", tag: "v1.2.1"
```

Name the Admin API `:operations` (`default_access :read_only`). Users registers collection and member endpoints on that API and passes each `operations:` registration only through `api: :operations`. Hosts that already define `config.api :operations` (for example featured_in) do not add a second named-API block in this gem.

Enable `:accessible` and `:api_access_point` on the admin root that holds operations keys. Dummy does this on `AdminRoot` and `Workspace`. Allow `RecordingStudioApi::ApiClient` in `access_actor_types`.

## Auth

Bearer access token from OAuth `client_credentials` on the operations token path:

```http
POST /recording_studio_api/apis/operations/oauth/token
Content-Type: application/json

{ "grant_type": "client_credentials", "client_id": "…", "client_secret": "…" }
```

Then:

```http
Authorization: Bearer <access_token>
Accept: application/json
```

The API client’s `AccessGrant.actor` is the Accessible actor. Grant that client on **AdminRoot**.

| Actor | `GET` list / show | `POST` / `PATCH` |
| --- | --- | --- |
| Accessible `:edit` on **AdminRoot** (operations token) | Yes | Yes |
| Accessible `:view` on **AdminRoot** (operations token) | Yes | `403` |
| Operations token without AdminRoot `:view` | `403` | `403` |
| Workspace-only grant, no AdminRoot | `403` | `403` |
| Public token on operations | Rejected | Rejected |
| Missing token | `401` | `401` |

Public `/api/v1/users` is not registered (`404`). Public `GET`/`PATCH /api/v1/users/:id/profile` are registered. There is no `DELETE`.

Users registers GET+POST on `users`, GET+PATCH on `users/:id`, and GET+PATCH on `users/:id/profile`. There is no `users/count` route. Read the user total from the `users-total` MCP tool below. RecordingStudio_api **v0.6.5+** dispatches with `registered_endpoint_registry.match(path:, http_verb:)`, so POST and PATCH reach the right handlers. Pin **v0.11.0** in the host Gemfile (Trashable query helpers via `recording_studio_trashable` `v0.11.0`, `require: false`, plus Metrics `v0.5.0`, `require: false`). Users does not patch API dispatch.

## Routes

Mount prefix is the host’s API engine path. Dummy uses `/recording_studio_api`. Operations version is `v1`.

| Method | Path | Who | Notes |
| --- | --- | --- | --- |
| `GET` | `/recording_studio_api/apis/operations/v1/users` | AdminRoot `:view` | Offset list (`page`, `per_page`; default 50, max 100). Same order as Admin users. |
| `GET` | `/recording_studio_api/apis/operations/v1/users/:id` | AdminRoot `:view` | One user |
| `GET` | `/recording_studio_api/apis/operations/v1/users/:id/profile` | AdminRoot `:view` | Name, email, avatar. Phone when `profile_phone_enabled` and the number is shown. |
| `POST` | `/recording_studio_api/apis/operations/v1/users` | AdminRoot `:edit` | Password: `create_user!`. No password and one-time codes on: `create_unconfirmed_user!`. No password and one-time codes off: `422` |
| `PATCH` | `/recording_studio_api/apis/operations/v1/users/:id` | AdminRoot `:edit` | Profile fields only (`record_profile!`) |
| `PATCH` | `/recording_studio_api/apis/operations/v1/users/:id/profile` | AdminRoot `:edit` | Given and family name. Phone fields when `profile_phone_enabled`. |
| `GET` | `/recording_studio_api/api/v1/users/:id/profile` | Own profile (`AccessGrant#owner`) | Same profile payload. Other people's ids return `403`. |
| `PATCH` | `/recording_studio_api/api/v1/users/:id/profile` | Own profile, grant `:edit` | Same writes as operations profile. |

Send writable fields at the JSON root. Do not wrap them in `attributes`.

`users` (index), `users_create`, `users_update`, and `profile_update` pass `input_contract` on `RecordingStudioApi.register_endpoint`. Index declares `page` and `per_page` (offset paging; default 50, max 100). OpenAPI and MCP 0.17 copy `input_contract` fields into the operation schema. Index sets `reject_unknown` to `false`, so extra query keys are ignored and a non-integer `page` still falls back to page 1. `users_create`, `users_update`, and `profile_update` set `reject_unknown` to `true`, so extra keys return `422` with `Unknown parameters` naming the field. Those write tool schemas set `additionalProperties` to `false`. `email` is required on create. Update and profile update declare `id` (path) and `email` so `PATCH` can still return the explicit email error. Update does not declare `password`. Sending `email` on update or profile update returns `422`. Profile update declares `first_name` and `last_name` besides `id` and `email`. When `config.profile_phone_enabled` is true it also declares `phone_country`, `phone_number`, and `show_phone_number`. The API schema is built at boot, so change the flag in an initializer and restart.

## Metric tools

`metrics_for("User", api: :operations)` stays empty. Catalog metric tools are named `users-total`, `users-signups`, `users-total_over_time`, `users-by_method`, `users-confirmation`, and `otp_challenges-failed_over_time`. Hosts include the registered list with `include_tools *RecordingStudioUser::McpCopy.tool_names(api: :operations)`. That splat omits `users-confirmation` when the users table or `confirmed_at` is missing, because `Metrics.define_confirmation` does not register it. Endpoint MCP wording lives in `RecordingStudioUser::McpCopy`. Named tools include `users`, `users_create`, `users_show`, `users_update`, `profile_show`, and `profile_update`. Metric MCP titles and descriptions are the catalog strings. OpenAPI names view or edit access to the admin area.

An operations client that passes `RecordingStudioUser::Api::Access.can_view?` sees those tools.

`users-signups` and `users-total_over_time` accept `from`, `to`, and `interval` (`day`, `week`, `month`, `year`). MCP also accepts `start` and `start_at` as aliases of `from`, and `end` and `end_at` as aliases of `to`. `users-total`, `users-by_method`, and `users-confirmation` accept none of those arguments. None of these five tools accept `group_by` or `filters`.

A client that fails `can_view?` does not see the tools. `RecordingStudioMcp::Dispatcher.call` for `users-total` with a client that passes the check returns metric `users.total` and a `value` equal to the user count. `RecordingStudioMcp::MetricTools.execute` of that tool with a client that fails the check raises `RecordingStudioApi::AuthorizationError` with message `Not authorized to run this metric`.

## Fields

Serialized keys on users endpoints: `id`, `email`, `first_name`, `last_name`, `time_zone`, `confirmed_at`, `created_at`, `updated_at`, `registered_with`, `identity_providers` (provider names), `additional_profile_attributes` (allowlisted extras only, default `locale`). When `config.profile_phone_enabled` is true, each user also includes `phone_country`, `phone_number`, and `show_phone_number`. Site admins see `phone_number` here even when `show_phone_number` is false.

Serialized keys on profile endpoints: `first_name`, `last_name`, `email`, `avatar`. `avatar` is `RecordingStudioAttachable.attachment_payload` for the profile image recording (`{id, kind, name, urls}`), or `null` when there is no photo. There is no location field. This payload is how the person appears to others. When `config.profile_phone_enabled` is true it includes `show_phone_number`. It includes `phone_country` and `phone_number` only when `show_phone_number` is true and a number is saved. A hidden number stays on the operations user payload and off this profile payload.

Never returned: password digests, password params, reset/confirmation/unlock tokens, OTP secrets, or other credentials.

Writable on create: `email` (required), `password`, `password_confirmation`, `first_name`, `last_name`, `time_zone`, allowlisted extra profile keys. Password create applies profile fields through `create_user!`. OTP create still calls `create_unconfirmed_user!(email:)` then `record_profile!` for any profile fields.

Writable on update (`users_update`): `first_name`, `last_name`, `time_zone`, allowlisted extra profile keys. `password` and `password_confirmation` are unknown fields and return `422`. Sending `email` returns `422` with `email cannot be changed through the operations users API`. People change their own email on the signed-in Change email screen when `config.email_change_enabled` is true. That setting defaults to `false`. This API stays read-only for email. People change or set their own password on the signed-in password screen when `config.password_change_enabled` is true. That screen sends a code, checks the code, then asks for the new password. That setting defaults to `false`. This API stays read-only for password.

Writable on profile update (`profile_update`): `first_name`, `last_name`. When `config.profile_phone_enabled` is true, also `phone_country`, `phone_number`, and `show_phone_number`. A blank `phone_number` clears the number and the country. Omitting those keys leaves the saved number alone. Sending `email` returns the same `422`. Time zone, extras, password, and avatar writes are unknown fields and return `422`. While the flag is false, the phone keys are unknown and return `422`.

## Create

With a password, `POST` calls `create_user!(confirm: true)`. A staff editor created the account, so it is confirmed without an email code. `registered_with` stays `password` and the People-root Profile is recorded, including the owner grant. Admin create does not emit `registration.completed` and does not accept a signup `source`. Public password sign-up is a different path. It leaves the account unconfirmed, stores the name fields on `pending_profile_attributes`, and records the Profile only after the email code is confirmed.

Omit `password` (or send blank) while one-time codes are enabled (`RecordingStudioUser.config.otp_enabled?`). `POST` calls `create_unconfirmed_user!`. That method sets `registered_with` to `otp`, skips the confirmation email, and does not call `skip_confirmation!`. The account stays unconfirmed and Terms are not accepted. Profile fields on that request go through `record_profile!`. Omit them and no Profile is recorded. The Profile row is written for an unconfirmed account, and the owner grant waits until the account is confirmed.

Omit `password` while one-time codes are off. `POST` returns `422` with `password is required` and creates no user.

## Examples

List:

```http
GET /recording_studio_api/apis/operations/v1/users?page=1&per_page=50
Authorization: Bearer <operations_token>
```

```json
{
  "records": [
    {
      "id": "…",
      "email": "ada@example.com",
      "first_name": "Ada",
      "last_name": "Lovelace",
      "time_zone": "UTC",
      "confirmed_at": "2026-10-08T00:00:00.000Z",
      "created_at": "2026-10-08T00:00:00.000Z",
      "updated_at": "2026-10-08T00:00:00.000Z",
      "registered_with": "otp",
      "identity_providers": ["google_oauth2"],
      "additional_profile_attributes": { "locale": "en" }
    }
  ],
  "meta": { "page": 1, "per_page": 50, "total_count": 12, "total_pages": 1 }
}
```

Create without a password while one-time codes are on:

```http
POST /recording_studio_api/apis/operations/v1/users
Authorization: Bearer <operations_token>
Content-Type: application/json

{ "email": "new@example.com" }
```

```json
{
  "id": "…",
  "email": "new@example.com",
  "first_name": null,
  "last_name": null,
  "time_zone": null,
  "confirmed_at": null,
  "created_at": "2026-10-08T00:00:00.000Z",
  "updated_at": "2026-10-08T00:00:00.000Z",
  "registered_with": "otp",
  "identity_providers": [],
  "additional_profile_attributes": {}
}
```

Create with a password (same path; `registered_with` is `password`):

```http
POST /recording_studio_api/apis/operations/v1/users
Authorization: Bearer <operations_token>
Content-Type: application/json

{
  "email": "pat@example.com",
  "password": "a-real-password",
  "first_name": "Pat",
  "last_name": "Chable",
  "time_zone": "UTC"
}
```

Update profile:

```http
PATCH /recording_studio_api/apis/operations/v1/users/:id
Authorization: Bearer <operations_token>
Content-Type: application/json

{ "first_name": "Patricia", "time_zone": "UTC", "locale": "fr" }
```

Response is the same user object shape; `email` is unchanged. Do not send `email` — the API returns `422`.

Show:

```http
GET /recording_studio_api/apis/operations/v1/users/:id
Authorization: Bearer <operations_token>
```

Same object shape as create.

Show profile:

```http
GET /recording_studio_api/apis/operations/v1/users/:id/profile
Authorization: Bearer <operations_token>
```

```json
{
  "first_name": "Ada",
  "last_name": "Lovelace",
  "email": "ada@example.com",
  "avatar": null
}
```

Update profile names:

```http
PATCH /recording_studio_api/apis/operations/v1/users/:id/profile
Authorization: Bearer <operations_token>
Content-Type: application/json

{ "first_name": "Patricia", "last_name": "Chable" }
```

Response is the profile object. Do not send `email` — the API returns `422`.

Public callers use `/recording_studio_api/api/v1/users/:id/profile` with a public token. Only `AccessGrant#owner` may read or patch that id.
