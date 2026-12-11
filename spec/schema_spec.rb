# frozen_string_literal: true

require "digest"
require "spec_helper"
require "json-schema"

RSpec.describe "the conformance corpus" do
  let(:root) { File.expand_path("..", __dir__) }

  it "validates against the unitsdb-locale schema" do
    schema = JSON.parse(File.read(File.join(root, "schema/unitsdb-locale.schema.json")))
    corpus = JSON.parse(File.read(File.join(root, "conformance/index.json")))
    errors = JSON::Validator.fully_validate(schema, corpus, errors_as_objects: true)
    expect(errors).to be_empty
  end

  it "matches the checksum seal in the conformance manifest" do
    manifest = JSON.parse(File.read(File.join(root, "conformance/manifest.json")))
    corpus = JSON.parse(File.read(File.join(root, "conformance/index.json")))
    actual = Digest::SHA256.hexdigest(File.read(File.join(root, "conformance/index.json")))
    expect(actual).to eq(manifest.fetch("sha256"))
    expect(manifest.fetch("schema_version")).to eq(corpus.fetch("schema_version"))
    expect(manifest.fetch("corpus_version")).to eq(corpus.fetch("corpus_version"))
  end
end
