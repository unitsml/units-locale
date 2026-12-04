# frozen_string_literal: true

# Generates reports/coverage.md from mapping/cldr-units.tsv: the first
# 234-row CLDR→UnitsDB disposition audit. The mapping is a units-domain
# artifact; CLDR ids are provenance, never identity.
require "csv"

ROWS = CSV.read(File.expand_path("../mapping/cldr-units.tsv", __dir__), col_sep: "\t")
DISPOSITIONS = %w[expression alias gap review decision not-unit].freeze

counts = DISPOSITIONS.to_h { |d| [d, ROWS.count { |row| row[3] == d }] }
by_category = ROWS.group_by { |row| row[1] }.sort

File.open(File.expand_path("../reports/coverage.md", __dir__), "w") do |report|
  report.puts "# CLDR → UnitsDB coverage"
  report.puts
  report.puts "Generated from `mapping/cldr-units.tsv` (#{ROWS.size} CLDR long unit ids)."
  report.puts
  report.puts "| Disposition | Count |"
  report.puts "|---|---|"
  DISPOSITIONS.each { |d| report.puts "| #{d} | #{counts[d]} |" }
  report.puts
  report.puts "## By category"
  report.puts
  report.puts "| Category | Total | expression | alias | gap | review | decision | not-unit |"
  report.puts "|---|---|---|---|---|---|---|---|"
  by_category.each do |category, rows|
    report.puts "| #{category} | #{rows.size} | " +
      DISPOSITIONS.map { |d| rows.count { |r| r[3] == d } }.join(" | ") + " |"
  end
  report.puts
  report.puts "## Verified gaps"
  report.puts
  ROWS.select { |row| row[3] == "gap" }.each { |row| report.puts "- `#{row[0]}` — #{row[2]}" }
  report.puts
  report.puts "## Semantic reviews"
  report.puts
  ROWS.select { |row| row[3] == "review" }.each { |row| report.puts "- `#{row[0]}` — #{row[4]}" }
  report.puts
  report.puts "## Model decisions"
  report.puts
  ROWS.select { |row| row[3] == "decision" }.each { |row| report.puts "- `#{row[0]}` — #{row[2]}" }
end

puts "coverage: #{ROWS.size} ids -> #{counts.inspect}"
