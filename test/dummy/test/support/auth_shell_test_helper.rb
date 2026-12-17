# frozen_string_literal: true

module AuthShellTestHelper
  AUTH_SHELL_CLASSES = %w[
    flex
    w-full
    justify-center
    pt-[min(18vh,9rem)]
    pb-12
  ].freeze

  def assert_top_weighted_auth_shell(body)
    shells = Nokogiri::HTML(body).css("div").select do |node|
      node["class"].to_s.include?("pt-[min(18vh,9rem)]")
    end

    assert_equal 1, shells.size, "expected one top-weighted auth shell"
    assert_equal AUTH_SHELL_CLASSES, shells.first["class"].to_s.split
    refute_includes body, "min-h-dvh"
  end
end
