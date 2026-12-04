# frozen_string_literal: true

require "spec_helper"
require "json-schema"

RSpec.describe "the conformance corpus" do
  it "validates against the units-locale schema" do
    schema = JSON.parse(File.read(File.expand_path("../schema/units-locale.schema.json", __dir__)))
    corpus = JSON.parse(File.read(File.expand_path("../conformance/index.json", __dir__)))
    errors = JSON::Validator.fully_validate(schema, corpus, errors_as_objects: true)
    expect(errors).to be_empty
  end
end
