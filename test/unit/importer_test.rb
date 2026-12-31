# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class RedverkTagsImporterTest < ActiveSupport::TestCase
  include RedverkTagsTestHelper
  # Creating tables ends a transaction in MySQL.
  self.use_transactional_tests = false

  def setup
    db.create_table(:old_tags, force: true) { |t| t.string :name }
    db.create_table(:old_taggings, force: true) do |t|
      t.integer :tag_id
      t.integer :taggable_id
      t.string :taggable_type
    end
  end

  def teardown
    super
    db.drop_table(:old_tags)
    db.drop_table(:old_taggings)
    RedverkTagging.delete_all
    RedverkTag.delete_all
  end

  def db
    ActiveRecord::Base.connection
  end

  def test_import_twice
    db.execute("INSERT INTO old_tags (id, name) VALUES (1, 'Bug'), (2, 'bug'), (3, '#{'x' * 80}')")
    db.execute('INSERT INTO old_taggings (tag_id, taggable_id, taggable_type) VALUES ' \
               "(1, 1, 'Issue'), (2, 1, 'Issue'), (2, 2, 'Issue'), (1, 3, 'Contact'), (1, 99999, 'Issue'), (3, 1, 'Issue')")
    2.times do
      result = RedverkTags::Importer.new('old_tags', 'old_taggings').call
      assert_equal [1, 2, 1], [result[:tags], result[:issues], result[:skipped].size]
    end
    assert_equal [1, 2], RedverkTagging.pluck(:issue_id).sort
  end

  def test_unknown_table
    assert_raises(RedverkTags::Importer::Error) { RedverkTags::Importer.new('nope', 'old_taggings').call }
  end
end
