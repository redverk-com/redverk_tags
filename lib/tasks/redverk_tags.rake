# frozen_string_literal: true

namespace :redverk_tags do
  desc <<~TEXT
    Copies issue tags from another tag plugin. Nothing is changed or removed in the old tables,
    and it can be run again. Works with tables like those of acts-as-taggable-on.

      rake redverk_tags:import TAGS=tags TAGGINGS=taggings RAILS_ENV=production
  TEXT
  task import: :environment do
    tags = ENV.fetch('TAGS', 'tags')
    taggings = ENV.fetch('TAGGINGS', 'taggings')
    result = RedverkTags::Importer.new(tags, taggings).call
    puts "Imported #{result[:tags]} tags on #{result[:issues]} issues."
    puts "Skipped, longer than #{RedverkTag::MAX_LENGTH} characters: #{result[:skipped].join(', ')}" if result[:skipped].any?
  rescue RedverkTags::Importer::Error => e
    abort e.message
  end
end
