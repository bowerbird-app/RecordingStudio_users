# frozen_string_literal: true

require "test_helper"

class ApiTest < Minitest::Test
  module ApiAccessOverride
    def authorized_on_admin_root?(context, role)
      result = authorization_result
      return super if result.nil?

      result.call(context, role)
    end

    attr_accessor :authorization_result
  end

  class FakeGrant
    def initialize(actor, owner: actor)
      @actor = actor
      @owner = owner
    end

    attr_reader :actor, :owner
  end

  class FakeContext
    def initialize(actor:, params: {}, api_key: nil, owner: nil)
      @access_grant = FakeGrant.new(actor, owner: owner || actor)
      @params = params
      @api_key = api_key
    end

    attr_reader :access_grant, :params, :api_key
  end

  def setup
    @authorize_admin_root = true
    access = RecordingStudioUser::Api::Access
    unless access.singleton_class.ancestors.include?(ApiAccessOverride)
      access.singleton_class.prepend(ApiAccessOverride)
    end
    access.authorization_result = ->(_context, _role) { @authorize_admin_root }
  end

  def teardown
    RecordingStudioUser::Api::Access.authorization_result = nil
    remove_test_recording_studio_api!
  end

  def test_registration_is_a_noop_without_recording_studio_api
    refute Object.const_defined?(:RecordingStudioApi, false)
    assert_nil RecordingStudioUser::Api.register!
  end

  def test_gemspec_requires_recording_studio_api_1
    gemspec = File.read(File.expand_path("../recording_studio_user.gemspec", __dir__))

    assert_includes gemspec, 'spec.add_dependency "recording_studio_api", ">= 1.1", "< 2.0"'
    assert_includes gemspec, 'spec.add_dependency "recording_studio", ">= 7.1", "< 8.0"'
  end

  def test_engine_registers_api_when_present
    engine = File.read(File.expand_path("../lib/recording_studio_user/engine.rb", __dir__))
    registration = File.read(File.expand_path("../lib/recording_studio_user/api/registration.rb", __dir__))
    profile = File.read(File.expand_path("../lib/recording_studio_user/api/registration/profile.rb", __dir__))

    assert_includes engine, 'initializer "recording_studio_user.api"'
    assert_includes engine, "RecordingStudioUser::Api.register!"
    assert_includes engine, 'initializer "recording_studio_user.mcp", after: "recording_studio_user.api"'
    assert_includes registration, "RecordingStudioApi.register_endpoint"
    assert_includes registration, "return unless RecordingStudioApi.respond_to?(:register_endpoint)"
    assert_includes registration, "handler: Index"
    assert_includes registration, "handler: Create"
    assert_includes registration, "handler: Show"
    assert_includes registration, "handler: Update"
    assert_includes profile, "handler: ProfileShow"
    assert_includes profile, "handler: ProfileUpdate"
    assert_includes registration, "input_contract:"
    assert_includes registration, "api: USERS_API"
    assert_includes registration, "scope_id: false"
    assert_includes registration, "not recordings in a root"
    refute_includes registration, "UserCount"
    refute_includes registration, "OPERATIONS_API"
    refute_includes registration, "api: :public"
    assert_includes profile, "PUBLIC_API"
    refute_includes registration, "http_verb: :delete"
  end

  def test_users_registration_is_idempotent
    api = install_test_recording_studio_api!

    2.times { RecordingStudioUser::Api.register! }

    operations = names_for(api, :operations)
    public_names = names_for(api, :public)
    assert_equal %i[users users_create users_show users_update profile_show profile_update], operations
    assert_equal %i[profile_show profile_update], public_names
    refute_includes operations, :user_count
  end

  def test_users_endpoints_register_on_operations_not_public
    api = install_test_recording_studio_api!

    RecordingStudioUser::Api.register!

    operations = names_for(api, :operations)
    public_names = names_for(api, :public)
    assert_equal %i[users users_create users_show users_update profile_show profile_update], operations
    assert_equal %i[profile_show profile_update], public_names
    refute(api.registrations.any? { |entry| entry.fetch(:http_verb) == :delete })

    index = registration_named(api, :users)
    assert_equal :get, index.fetch(:http_verb)
    assert_equal "users", index.fetch(:path)

    create = registration_named(api, :users_create)
    assert_equal :post, create.fetch(:http_verb)
    assert_equal "users", create.fetch(:path)

    show = registration_named(api, :users_show)
    assert_equal :get, show.fetch(:http_verb)
    assert_equal "users/:id", show.fetch(:path)
    assert_equal false, show.fetch(:scope_id)

    update = registration_named(api, :users_update)
    assert_equal :patch, update.fetch(:http_verb)
    assert_equal "users/:id", update.fetch(:path)
    assert_equal false, update.fetch(:scope_id)
    assert_equal :edit, update.fetch(:required_role)

    profile_show = registration_named(api, :profile_show)
    assert_equal :get, profile_show.fetch(:http_verb)
    assert_equal "users/:id/profile", profile_show.fetch(:path)
    assert_equal false, profile_show.fetch(:scope_id)
    assert_equal RecordingStudioUser::Api::ProfileShow, profile_show.fetch(:handler)

    profile_update = registration_named(api, :profile_update)
    assert_equal :patch, profile_update.fetch(:http_verb)
    assert_equal "users/:id/profile", profile_update.fetch(:path)
    assert_equal false, profile_update.fetch(:scope_id)
    assert_equal :edit, profile_update.fetch(:required_role)
    assert_equal RecordingStudioUser::Api::ProfileUpdate, profile_update.fetch(:handler)

    public_show = registration_named(api, :profile_show, api_name: :public)
    public_update = registration_named(api, :profile_update, api_name: :public)
    assert_equal RecordingStudioUser::Api::ProfileShow, public_show.fetch(:handler)
    assert_equal RecordingStudioUser::Api::ProfileUpdate, public_update.fetch(:handler)
    assert_equal profile_show.fetch(:path), public_show.fetch(:path)
    assert_equal :edit, public_update.fetch(:required_role)

    refute index.key?(:scope_id)
    refute create.key?(:scope_id)
    refute index.key?(:required_role)
    refute create.key?(:required_role)
    refute show.key?(:required_role)
    refute profile_show.key?(:required_role)
  end

  def test_users_openapi_uses_plain_api_wording
    api = install_test_recording_studio_api!

    RecordingStudioUser::Api.register!

    index = registration_named(api, :users).fetch(:openapi)
    create = registration_named(api, :users_create).fetch(:openapi)
    show = registration_named(api, :users_show).fetch(:openapi)
    update = registration_named(api, :users_update).fetch(:openapi)

    assert_equal "List users", index.fetch(:summary)
    assert_equal "Paged users. page and per_page set offset paging. Same order as the Admin users screen. " \
                 "Requires view access to the admin area.",
                 index.fetch(:description)
    assert_equal "Create a user", create.fetch(:summary)
    assert_includes create.fetch(:description), "Pass a password to create a confirmed Devise user"
    assert_includes create.fetch(:description), "Requires edit access to the admin area"
    refute_includes create.fetch(:description), "Accessible"
    assert_equal "Show a user", show.fetch(:summary)
    assert_equal "One user. Secrets are never returned. Requires view access to the admin area.",
                 show.fetch(:description)
    refute_includes show.fetch(:description), "Accessible"
    assert_equal "Update a user", update.fetch(:summary)
    assert_equal "Updates profile fields. Email cannot be changed. Requires edit access to the admin area.",
                 update.fetch(:description)
    refute_includes update.fetch(:description), "Accessible"
    refute_includes index.fetch(:description), "Accessible"

    profile_show = registration_named(api, :profile_show).fetch(:openapi)
    profile_update = registration_named(api, :profile_update).fetch(:openapi)
    assert_equal "Show a profile", profile_show.fetch(:summary)
    assert_includes profile_show.fetch(:description), "Name, avatar, and email"
    assert_includes profile_show.fetch(:description), "Requires view access to the admin area"
    refute_includes profile_show.fetch(:description), "Accessible"
    refute_includes profile_show.fetch(:description), "location"
    assert_equal "Update a profile", profile_update.fetch(:summary)
    assert_includes profile_update.fetch(:description), "given and family name"
    assert_includes profile_update.fetch(:description), "Requires edit access to the admin area"
    refute_includes profile_update.fetch(:description), "Accessible"
    refute_includes profile_update.fetch(:description), "location"

    public_show = registration_named(api, :profile_show, api_name: :public).fetch(:openapi)
    public_update = registration_named(api, :profile_update, api_name: :public).fetch(:openapi)
    assert_includes public_show.fetch(:description), "own People-directory profile"
    refute_includes public_show.fetch(:description), "admin area"
    refute_includes public_show.fetch(:description), "Accessible"
    assert_includes public_update.fetch(:description), "own People-directory profile"
    refute_includes public_update.fetch(:description), "admin area"
    refute_includes public_update.fetch(:description), "Accessible"
  end

  def test_create_and_update_register_input_contracts_for_writable_fields
    api = install_test_recording_studio_api!

    RecordingStudioUser::Api.register!

    create = registration_named(api, :users_create).fetch(:input_contract)
    assert_equal true, create.fetch(:reject_unknown)
    create_fields = create.fetch(:fields)
    assert_equal true, create_fields.fetch(:email).fetch(:required)
    assert_equal :string, create_fields.fetch(:email).fetch(:type)
    assert_equal :string, create_fields.fetch(:password).fetch(:type)
    assert_equal :string, create_fields.fetch(:password_confirmation).fetch(:type)
    assert_equal :string, create_fields.fetch(:first_name).fetch(:type)
    assert_equal :string, create_fields.fetch(:last_name).fetch(:type)
    assert_equal :string, create_fields.fetch(:time_zone).fetch(:type)
    assert_equal :hash, create_fields.fetch(:additional_profile_attributes).fetch(:type)
    assert_equal :string, create_fields.fetch(:locale).fetch(:type)
    refute create_fields.fetch(:password)[:required]
    refute create_fields.fetch(:first_name)[:required]

    update = registration_named(api, :users_update).fetch(:input_contract)
    assert_equal true, update.fetch(:reject_unknown)
    update_fields = update.fetch(:fields)
    assert_equal :string, update_fields.fetch(:first_name).fetch(:type)
    assert_equal :string, update_fields.fetch(:last_name).fetch(:type)
    assert_equal :string, update_fields.fetch(:time_zone).fetch(:type)
    assert_equal :hash, update_fields.fetch(:additional_profile_attributes).fetch(:type)
    assert_equal :string, update_fields.fetch(:locale).fetch(:type)
    assert_equal :string, update_fields.fetch(:id).fetch(:type)
    assert_equal :string, update_fields.fetch(:email).fetch(:type)
    refute update_fields.fetch(:email)[:required]
    refute update_fields.key?(:password)
    refute update_fields.key?(:password_confirmation)
    refute update_fields.fetch(:first_name)[:required]

    index = registration_named(api, :users).fetch(:input_contract)
    assert_equal false, index.fetch(:reject_unknown)
    index_fields = index.fetch(:fields)
    assert_equal :string, index_fields.fetch(:page).fetch(:type)
    assert_equal :string, index_fields.fetch(:per_page).fetch(:type)
    refute index_fields.fetch(:page)[:required]
    refute index_fields.fetch(:per_page)[:required]
    refute index_fields.key?(:pagination_token)
    refute index_fields.key?(:limit)

    show = registration_named(api, :users_show)
    refute show[:input_contract]

    profile_update = registration_named(api, :profile_update).fetch(:input_contract)
    assert_equal true, profile_update.fetch(:reject_unknown)
    profile_fields = profile_update.fetch(:fields)
    assert_equal :string, profile_fields.fetch(:first_name).fetch(:type)
    assert_equal :string, profile_fields.fetch(:last_name).fetch(:type)
    assert_equal :string, profile_fields.fetch(:id).fetch(:type)
    assert_equal :string, profile_fields.fetch(:email).fetch(:type)
    refute profile_fields.key?(:time_zone)
    refute profile_fields.key?(:additional_profile_attributes)
    refute profile_fields.key?(:locale)
    refute profile_fields.key?(:password)
    refute profile_fields.key?(:avatar)

    profile_show = registration_named(api, :profile_show)
    refute profile_show[:input_contract]
  end

  def test_serialize_omits_secrets_and_lists_identity_providers
    identity = Struct.new(:provider).new("google_oauth2")
    user = Struct.new(
      :id, :email, :confirmed_at, :created_at, :updated_at, :registered_with, :identities, :encrypted_password
    ).new(
      "user-1",
      "ada@example.com",
      Time.utc(2026, 1, 2, 3, 4, 5),
      Time.utc(2026, 1, 1, 0, 0, 0),
      Time.utc(2026, 1, 3, 0, 0, 0),
      "otp",
      [identity],
      "DIGEST"
    )
    payload = without_profile_lookup { RecordingStudioUser::Api::Serialize.user(user) }

    assert_equal "user-1", payload.fetch(:id)
    assert_equal "ada@example.com", payload.fetch(:email)
    assert_equal "otp", payload.fetch(:registered_with)
    assert_equal ["google_oauth2"], payload.fetch(:identity_providers)
    assert_equal({}, payload.fetch(:additional_profile_attributes))
    refute payload.key?(:encrypted_password)
    refute payload.key?(:password)
    refute payload.key?(:reset_password_token)
    refute payload.key?(:remember_token)
    refute payload.key?(:confirmation_token)
    refute payload.key?(:otp_secret)
  end

  def test_serialize_refuses_a_remember_token
    error = assert_raises(RuntimeError) do
      RecordingStudioUser::Api::Serialize.assert_no_secrets!(id: "user-1", remember_token: "secret")
    end

    assert_includes error.message, "remember_token"
  end

  def test_serialize_profile_returns_name_email_and_nil_avatar
    user = Struct.new(:id, :email, :registered_with, :identities, keyword_init: true).new(
      id: "user-1",
      email: "ada@example.com",
      registered_with: "otp",
      identities: []
    )
    payload = without_profile_lookup do
      with_singleton_method(RecordingStudioUser.singleton_class, :profile_image_recording_for, proc {}) do
        RecordingStudioUser::Api::Serialize.profile(user, actor: :staff)
      end
    end

    assert_equal({ first_name: nil, last_name: nil, email: "ada@example.com", avatar: nil }, payload)
    refute payload.key?(:id)
    refute payload.key?(:time_zone)
    refute payload.key?(:registered_with)
    refute payload.key?(:location)
  end

  def test_serialize_profile_uses_attachment_payload_for_avatar
    user = Struct.new(:id, :email, :registered_with, :identities, keyword_init: true).new(
      id: "user-1",
      email: "ada@example.com",
      registered_with: "otp",
      identities: []
    )
    image = Object.new
    actor_seen = nil
    recording_seen = nil
    attachable = Module.new do
      define_singleton_method(:attachment_payload) do |recording, actor:|
        recording_seen = recording
        actor_seen = actor
        { id: "att-1", kind: "image", name: "Profile", urls: { file: "/files/att-1" } }
      end
    end
    payload = without_profile_lookup do
      with_singleton_method(RecordingStudioUser.singleton_class, :profile_image_recording_for, proc { |_record|
        image
      }) do
        with_const(:RecordingStudioAttachable, attachable) do
          RecordingStudioUser::Api::Serialize.profile(user, actor: :staff)
        end
      end
    end

    assert_equal image, recording_seen
    assert_equal :staff, actor_seen
    assert_equal(
      { id: "att-1", kind: "image", name: "Profile", urls: { file: "/files/att-1" } },
      payload.fetch(:avatar)
    )
    assert_equal "ada@example.com", payload.fetch(:email)
    refute payload.key?(:location)
  end

  def test_access_uses_admin_root_view_and_edit_roles
    access = File.read(File.expand_path("../lib/recording_studio_user/api/access.rb", __dir__))

    assert_includes access, "authorized_on_admin_root?(context, :edit)"
    assert_includes access, "authorized_on_admin_root?(context, :view)"
    assert_includes access, "RecordingStudioAccessible.admin?"
    assert_includes access, "def authorize_own_profile!"
    assert_includes access, "grant.owner"
    refute_includes access, "class_eval"
    refute_includes access, ".prepend"
  end

  def test_params_slice_writable_fields_and_top_level_extras
    context = FakeContext.new(
      actor: :staff,
      params: {
        email: "ada@example.com",
        password: "secret",
        first_name: "Ada",
        locale: "fr",
        admin: true,
        encrypted_password: "nope"
      }
    )
    attributes = RecordingStudioUser::Api::Params.create_attributes(context)

    assert_equal "ada@example.com", attributes[:email]
    assert_equal "secret", attributes[:password]
    assert_equal "Ada", attributes[:first_name]
    assert_equal({ locale: "fr" }, attributes[:additional_profile_attributes])
    refute attributes.key?(:admin)
    refute attributes.key?(:encrypted_password)
  end

  def test_profile_update_attributes_reject_email_and_keep_names_only
    context = FakeContext.new(
      actor: :staff,
      params: { id: "user-1", email: "new@example.com", first_name: "Ada", time_zone: "UTC" }
    )
    error = with_api_errors do
      assert_raises(RecordingStudioApi::InvalidActionInputError) do
        RecordingStudioUser::Api::Params.profile_update_attributes(context)
      end
    end
    assert_match(/email cannot be changed/, error.message)

    names = RecordingStudioUser::Api::Params.profile_update_attributes(
      FakeContext.new(
        actor: :staff,
        params: { id: "user-1", first_name: "Ada", last_name: "Lovelace", time_zone: "UTC", locale: "fr" }
      )
    )
    assert_equal({ first_name: "Ada", last_name: "Lovelace" }, names)
    refute names.key?(:time_zone)
    refute names.key?(:email)
    refute names.key?(:locale)
    refute names.key?(:additional_profile_attributes)
  end

  def test_profile_phone_fields_follow_the_config_gate
    fields = RecordingStudioUser::Api::Params.profile_update_input_fields
    refute fields.key?(:phone_number)
    refute fields.key?(:phone_country)
    refute fields.key?(:show_phone_number)

    names = RecordingStudioUser::Api::Params.profile_update_attributes(
      FakeContext.new(actor: :staff, params: { first_name: "Ada", phone_number: "+61412345678", phone_country: "AU" })
    )
    refute names.key?(:phone_number)

    with_profile_phone(true) do
      enabled = RecordingStudioUser::Api::Params.profile_update_input_fields
      assert_equal :string, enabled.fetch(:phone_country).fetch(:type)
      assert_equal :string, enabled.fetch(:phone_number).fetch(:type)
      assert_equal :boolean, enabled.fetch(:show_phone_number).fetch(:type)
      refute enabled.fetch(:phone_number)[:required]

      sliced = RecordingStudioUser::Api::Params.profile_update_attributes(
        FakeContext.new(
          actor: :staff,
          params: {
            first_name: "Ada",
            phone_country: "AU",
            phone_number: "",
            show_phone_number: false,
            time_zone: "UTC"
          }
        )
      )
      assert_equal "AU", sliced[:phone_country]
      assert_equal "", sliced[:phone_number]
      assert_equal false, sliced[:show_phone_number]
      refute sliced.key?(:time_zone)
    end
  end

  def test_serialize_hides_a_private_number_on_the_profile_and_shows_it_to_operations
    profile = Struct.new(
      :first_name, :last_name, :time_zone, :additional_profile_attributes,
      :phone_country, :phone_number, :show_phone_number,
      keyword_init: true
    ) do
      def show_phone_number?
        show_phone_number
      end
    end.new(
      first_name: "Ada",
      last_name: "Lovelace",
      time_zone: "UTC",
      additional_profile_attributes: {},
      phone_country: "AU",
      phone_number: "+61412345678",
      show_phone_number: false
    )
    user = Struct.new(:id, :email, :registered_with, :identities, keyword_init: true).new(
      id: "user-1",
      email: "ada@example.com",
      registered_with: "otp",
      identities: []
    )

    hidden = with_profile_lookup(profile) do
      with_singleton_method(RecordingStudioUser.singleton_class, :profile_image_recording_for, proc {}) do
        RecordingStudioUser::Api::Serialize.profile(user, actor: :staff)
      end
    end
    assert_equal false, hidden.fetch(:show_phone_number)
    refute hidden.key?(:phone_number)
    refute hidden.key?(:phone_country)

    operations = with_profile_lookup(profile) do
      RecordingStudioUser::Api::Serialize.user(user)
    end
    assert_equal "+61412345678", operations.fetch(:phone_number)
    assert_equal "AU", operations.fetch(:phone_country)
    assert_equal false, operations.fetch(:show_phone_number)

    profile.show_phone_number = true
    shown = with_profile_lookup(profile) do
      with_singleton_method(RecordingStudioUser.singleton_class, :profile_image_recording_for, proc {}) do
        RecordingStudioUser::Api::Serialize.profile(user, actor: :staff)
      end
    end
    assert_equal "+61412345678", shown.fetch(:phone_number)
    assert_equal true, shown.fetch(:show_phone_number)
  end

  def test_update_attributes_reject_email
    context = FakeContext.new(
      actor: :staff,
      params: { id: "user-1", email: "new@example.com", first_name: "Ada" }
    )
    error = with_api_errors do
      assert_raises(RecordingStudioApi::InvalidActionInputError) do
        RecordingStudioUser::Api::Params.update_attributes(context)
      end
    end
    assert_match(/email cannot be changed/, error.message)
  end

  def test_update_attributes_allow_profile_fields_without_email
    context = FakeContext.new(actor: :staff, params: { id: "user-1", first_name: "Ada", locale: "fr" })
    attributes = RecordingStudioUser::Api::Params.update_attributes(context)

    assert_equal "Ada", attributes[:first_name]
    assert_equal({ locale: "fr" }, attributes[:additional_profile_attributes])
    refute attributes.key?(:email)
    refute attributes.key?(:password)
  end

  def test_update_attributes_reject_email_before_other_unknown_keys
    context = FakeContext.new(
      actor: :staff,
      params: { id: "user-1", email: "new@example.com", not_a_real_field: true }
    )
    error = with_api_errors do
      assert_raises(RecordingStudioApi::InvalidActionInputError) do
        RecordingStudioUser::Api::Params.update_attributes(context)
      end
    end
    assert_match(/email cannot be changed/, error.message)
  end

  def test_query_normalizes_page_and_per_page
    assert_equal 1, RecordingStudioUser::Api::Query.normalize_page(nil)
    assert_equal 1, RecordingStudioUser::Api::Query.normalize_page(0)
    assert_equal 3, RecordingStudioUser::Api::Query.normalize_page(3)
    assert_equal 50, RecordingStudioUser::Api::Query.normalize_per_page(nil)
    assert_equal 50, RecordingStudioUser::Api::Query.normalize_per_page(0)
    assert_equal 10, RecordingStudioUser::Api::Query.normalize_per_page(10)
    assert_equal 100, RecordingStudioUser::Api::Query.normalize_per_page(500)
  end

  def test_operations_list_orders_like_the_admin_screen
    admin = File.read(File.expand_path("../lib/recording_studio_user/admin.rb", __dir__))
    index = File.read(File.expand_path("../lib/recording_studio_user/api/index.rb", __dir__))

    assert_includes admin, "config.user_class.order(created_at: :desc)"
    assert_includes index, "config.user_class.order(created_at: :desc)"
    refute_includes index, "ordered_users"
    refute_includes index, "search_term"
    refute_includes admin, "paginate per_page"
    refute_includes File.read(File.expand_path("../lib/recording_studio_user/api/query.rb", __dir__)),
                    "pagination_token"
  end

  def test_create_requires_email_after_edit_authorization
    error = with_api_errors do
      assert_raises(RecordingStudioApi::InvalidActionInputError) do
        RecordingStudioUser::Api::Create.call(FakeContext.new(actor: :staff, params: { first_name: "Nico" }))
      end
    end
    assert_match(/email is required/, error.message)
  end

  def test_index_show_create_update_require_admin_root_roles
    @authorize_admin_root = false
    RecordingStudioUser::Api::Access.authorization_result = ->(_context, _role) { false }
    context = FakeContext.new(actor: :stranger, params: { id: "missing" })

    with_api_errors do
      assert_raises(RecordingStudioApi::AuthorizationError) do
        RecordingStudioUser::Api::Index.call(context)
      end
      assert_raises(RecordingStudioApi::AuthorizationError) do
        RecordingStudioUser::Api::Show.call(context)
      end
      assert_raises(RecordingStudioApi::AuthorizationError) do
        RecordingStudioUser::Api::Create.call(context)
      end
      assert_raises(RecordingStudioApi::AuthorizationError) do
        RecordingStudioUser::Api::Update.call(context)
      end
      assert_raises(RecordingStudioApi::AuthorizationError) do
        RecordingStudioUser::Api::ProfileShow.call(context)
      end
      assert_raises(RecordingStudioApi::AuthorizationError) do
        RecordingStudioUser::Api::ProfileUpdate.call(context)
      end
    end
  end

  def test_public_profile_show_allows_own_and_denies_other
    owner = fake_created_user(registered_with: "otp")
    other = fake_created_user(registered_with: "otp")
    other.id = "user-2"

    with_api_errors do
      with_singleton_method(RecordingStudioUser::Api::Users.singleton_class, :find!, proc { |context|
        context.params[:id] == owner.id ? owner : other
      }) do
        with_singleton_method(RecordingStudioUser.singleton_class, :profile_recording_for, proc { |_user| }) do
          payload = without_profile_lookup do
            with_singleton_method(RecordingStudioUser.singleton_class, :profile_image_recording_for, proc {}) do
              RecordingStudioUser::Api::ProfileShow.call(
                FakeContext.new(actor: owner, owner: owner, params: { id: owner.id }, api_key: "public")
              )
            end
          end
          assert_equal owner.email, payload.fetch(:email)

          assert_raises(RecordingStudioApi::AuthorizationError) do
            RecordingStudioUser::Api::ProfileShow.call(
              FakeContext.new(actor: owner, owner: owner, params: { id: other.id }, api_key: "public")
            )
          end
        end
      end
    end
  end

  def test_public_profile_update_skips_admin_edit_check
    @authorize_admin_root = false
    RecordingStudioUser::Api::Access.authorization_result = ->(_context, _role) { false }
    owner = fake_created_user(registered_with: "otp")
    owner.define_singleton_method(:touch) { true }
    owner.define_singleton_method(:reload) { owner }

    with_api_errors do
      with_singleton_method(RecordingStudioUser::Api::Users.singleton_class, :find!, proc { |_context| owner }) do
        directory = RecordingStudioUser::Directory.singleton_class
        with_singleton_method(RecordingStudioUser.singleton_class, :profile_recording_for, proc { |_user| }) do
          with_singleton_method(directory, :record_profile!, proc { |_user, **| }) do
            payload = without_profile_lookup do
              with_singleton_method(RecordingStudioUser.singleton_class, :profile_image_recording_for, proc {}) do
                RecordingStudioUser::Api::ProfileUpdate.call(
                  FakeContext.new(
                    actor: owner,
                    owner: owner,
                    params: { id: owner.id, first_name: "Public" },
                    api_key: "public"
                  )
                )
              end
            end
            assert_equal owner.email, payload.fetch(:email)
          end
        end
      end
    end
  end

  def test_create_with_password_calls_create_user!
    created = fake_created_user(registered_with: "password")
    calls = []
    with_api_errors do
      with_singleton_method(RecordingStudioUser.singleton_class, :create_user!, proc { |**kwargs|
        calls << kwargs
        created
      }) do
        with_singleton_method(RecordingStudioUser.singleton_class, :create_unconfirmed_user!, proc { |**|
          flunk "create_unconfirmed_user! must not run when a password is present"
        }) do
          events = registration_events do
            payload = without_profile_lookup do
              context = FakeContext.new(
                actor: :staff,
                params: { email: "ada@example.com", password: "secret", first_name: "Ada" }
              )
              RecordingStudioUser::Api::Create.call(context)
            end
            assert_equal "ada@example.com", payload.fetch(:email)
            assert_equal "password", payload.fetch(:registered_with)
          end
          assert_empty events
        end
      end
    end
    assert_equal "ada@example.com", calls.first[:email]
    assert_equal "secret", calls.first[:password]
    assert_nil calls.first[:password_confirmation]
    assert_equal :staff, calls.first[:actor]
    assert_equal true, calls.first[:confirm]
    assert_equal "Ada", calls.first[:first_name]
  end

  def test_create_without_password_calls_create_unconfirmed_user_when_otp_is_on
    created = fake_created_user(registered_with: "otp")
    calls = []
    profiles = []
    with_api_errors do
      with_otp_enabled(true) do
        with_singleton_method(RecordingStudioUser.singleton_class, :create_unconfirmed_user!, proc { |email:|
          calls << email
          created
        }) do
          with_singleton_method(RecordingStudioUser.singleton_class, :record_profile!, proc { |user, **kwargs|
            profiles << [user, kwargs]
            nil
          }) do
            with_singleton_method(RecordingStudioUser.singleton_class, :create_user!, proc { |**|
              flunk "create_user! must not run without a password"
            }) do
              events = registration_events do
                payload = without_profile_lookup { create_via_api(email: "ada@example.com", first_name: "Ada") }
                assert_equal "otp", payload.fetch(:registered_with)
              end
              assert_empty events
            end
          end
        end
      end
    end
    assert_equal ["ada@example.com"], calls
    assert_equal created, profiles.first[0]
    assert_equal "Ada", profiles.first[1][:first_name]
    assert_equal :staff, profiles.first[1][:actor]
  end

  def test_otp_create_without_names_skips_record_profile
    created = fake_created_user(registered_with: "otp")
    with_api_errors do
      with_otp_enabled(true) do
        with_singleton_method(RecordingStudioUser.singleton_class, :create_unconfirmed_user!, proc { |**|
          created
        }) do
          with_singleton_method(RecordingStudioUser.singleton_class, :record_profile!, proc { |*|
            flunk "record_profile! must not run when OTP create has no profile fields"
          }) do
            with_singleton_method(RecordingStudioUser.singleton_class, :create_user!, proc { |**|
              flunk "create_user! must not run without a password"
            }) do
              payload = without_profile_lookup { create_via_api(email: "ada@example.com") }
              assert_equal "otp", payload.fetch(:registered_with)
            end
          end
        end
      end
    end
  end

  def test_create_without_password_requires_a_password_when_otp_is_off
    with_api_errors do
      with_otp_enabled(false) do
        with_singleton_method(RecordingStudioUser.singleton_class, :create_unconfirmed_user!, proc { |**|
          flunk "create_unconfirmed_user! must not run when one-time codes are off"
        }) do
          with_singleton_method(RecordingStudioUser.singleton_class, :create_user!, proc { |**|
            flunk "create_user! must not run without a password"
          }) do
            error = assert_raises(RecordingStudioApi::InvalidActionInputError) { create_via_api(email: "ada@example.com") }
            assert_equal "password is required", error.message
          end
        end
      end
    end
  end

  def test_create_handler_calls_existing_user_methods_only
    directory = File.read(File.expand_path("../lib/recording_studio_user/directory.rb", __dir__))
    create = File.read(File.expand_path("../lib/recording_studio_user/api/create.rb", __dir__))

    assert_includes directory, "def create_user!(email:, password:, password_confirmation: nil"
    refute_includes directory, "def create_user!(email:, password: nil"
    assert_includes create, "RecordingStudioUser.create_user!"
    assert_includes create, "RecordingStudioUser.create_unconfirmed_user!"
    assert_includes create, "RecordingStudioUser.record_profile!"
    assert_includes create, "otp_enabled?"
    assert_includes create, "def unconfirmed_user!(email)"
    refute_includes create, "record_otp_create_profile!"
    refute_includes create, "create_passwordless_user!"
    refute_includes create, "RegistrationCompleted"
    refute_includes create, "skip_confirmation!"
    refute File.exist?(File.expand_path("../lib/recording_studio_user/directory/passwordless.rb", __dir__))
  end

  private

  def with_profile_phone(enabled)
    previous = RecordingStudioUser.config.profile_phone_enabled
    RecordingStudioUser.config.profile_phone_enabled = enabled
    yield
  ensure
    RecordingStudioUser.config.profile_phone_enabled = previous
  end

  def with_profile_lookup(profile)
    with_profile_phone(true) do
      singleton = RecordingStudioUser::Directory.singleton_class
      original = singleton.instance_method(:profile_for)
      verbose = $VERBOSE
      $VERBOSE = nil
      singleton.define_method(:profile_for) { |_record| profile }
      yield
    ensure
      $VERBOSE = nil
      singleton.define_method(:profile_for, original) if defined?(singleton) && defined?(original)
      $VERBOSE = verbose
    end
  end

  def without_profile_lookup
    singleton = RecordingStudioUser::Directory.singleton_class
    original = singleton.instance_method(:profile_for)
    verbose = $VERBOSE
    $VERBOSE = nil
    singleton.define_method(:profile_for) { |_record| nil }
    yield
  ensure
    $VERBOSE = nil
    singleton.define_method(:profile_for, original) if defined?(singleton) && defined?(original)
    $VERBOSE = verbose
  end

  def fake_created_user(registered_with:)
    Struct.new(:id, :email, :confirmed_at, :created_at, :updated_at, :registered_with, keyword_init: true).new(
      id: "user-1",
      email: "ada@example.com",
      confirmed_at: nil,
      created_at: Time.utc(2026, 1, 1),
      updated_at: Time.utc(2026, 1, 1),
      registered_with: registered_with
    )
  end

  def registration_events
    events = []
    event = RecordingStudioUser::RegistrationCompleted::EVENT
    subscriber = ActiveSupport::Notifications.subscribe(event) do |_name, _start, _finish, _id, payload|
      events << payload
    end
    yield
    events
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  def create_via_api(**params)
    with_transaction_passthrough do
      RecordingStudioUser::Api::Create.call(FakeContext.new(actor: :staff, params: params))
    end
  end

  def with_transaction_passthrough(&)
    with_singleton_method(
      ActiveRecord::Base.singleton_class,
      :transaction,
      proc { |*_args, **_kwargs, &inner| inner.call },
      &
    )
  end

  def with_otp_enabled(enabled)
    config = RecordingStudioUser.config
    singleton = config.singleton_class
    original = singleton.instance_method(:otp_enabled?)
    verbose = $VERBOSE
    $VERBOSE = nil
    singleton.define_method(:otp_enabled?) { enabled }
    $VERBOSE = verbose
    yield
  ensure
    $VERBOSE = nil
    singleton.define_method(:otp_enabled?, original) if defined?(singleton) && defined?(original) && original
    $VERBOSE = verbose
  end

  def with_const(name, value)
    previous = Object.const_defined?(name, false) ? Object.const_get(name, false) : :__missing__
    verbose = $VERBOSE
    $VERBOSE = nil
    Object.send(:remove_const, name) if previous != :__missing__
    Object.const_set(name, value)
    $VERBOSE = verbose
    yield
  ensure
    $VERBOSE = nil
    Object.send(:remove_const, name) if Object.const_defined?(name, false)
    Object.const_set(name, previous) if defined?(previous) && previous != :__missing__
    $VERBOSE = verbose
  end

  def with_singleton_method(singleton, name, implementation)
    original = singleton.instance_method(name)
    verbose = $VERBOSE
    $VERBOSE = nil
    singleton.define_method(name, implementation)
    $VERBOSE = verbose
    yield
  ensure
    $VERBOSE = nil
    singleton.define_method(name, original) if defined?(singleton) && defined?(original) && original
    $VERBOSE = verbose
  end

  def with_api_errors
    return yield if defined?(RecordingStudioApi::InvalidActionInputError)

    api = Module.new
    api.const_set(:AuthorizationError, Class.new(StandardError))
    invalid = Class.new(StandardError) do
      attr_reader :details

      def initialize(message = "Action input is invalid", details: [])
        super(message)
        @details = Array(details)
      end
    end
    api.const_set(:InvalidActionInputError, invalid)
    api.const_set(:NotFoundError, Class.new(StandardError))
    Object.const_set(:RecordingStudioApi, api)
    yield
  ensure
    if defined?(api) && api && Object.const_defined?(:RecordingStudioApi, false) && RecordingStudioApi.equal?(api)
      Object.send(:remove_const, :RecordingStudioApi)
    end
  end

  def names_for(api, api_name)
    api.registrations.select { |entry| entry.fetch(:api) == api_name }.map { |entry| entry.fetch(:name) }
  end

  def registration_named(api, name, api_name: :operations)
    found = api.registrations.find { |entry| entry[:name] == name && entry.fetch(:api) == api_name }
    refute_nil found, "missing #{name} on #{api_name}"
    found
  end

  def install_test_recording_studio_api!
    remove_test_recording_studio_api!
    refute Object.const_defined?(:RecordingStudioApi, false)

    api = Module.new do
      class << self
        attr_accessor :registrations

        def register_endpoint(name, **options)
          self.registrations ||= []
          registrations << { name: name, **options }
        end

        def registered_endpoint(name, api: :public)
          Array(registrations).find { |entry| entry[:name] == name && entry.fetch(:api, :public) == api }
        end
      end
    end
    Object.const_set(:RecordingStudioApi, api)
    @test_recording_studio_api = api
  end

  def remove_test_recording_studio_api!
    return unless defined?(@test_recording_studio_api) && @test_recording_studio_api
    return unless Object.const_defined?(:RecordingStudioApi, false)
    return unless RecordingStudioApi.equal?(@test_recording_studio_api)

    Object.send(:remove_const, :RecordingStudioApi)
    @test_recording_studio_api = nil
  end
end
