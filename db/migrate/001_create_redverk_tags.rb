# frozen_string_literal: true

class CreateRedverkTags < ActiveRecord::Migration[6.1]
  def change
    create_table :redverk_tags do |t|
      t.string :name, null: false, limit: 60
      # The name in lower case: "Backend" and "backend" are the same tag.
      t.string :name_key, null: false, limit: 60
      t.integer :color, null: false, default: 0
      # Suggested to everyone, and kept when no issue uses it.
      t.boolean :pinned, null: false, default: false
    end
    add_index :redverk_tags, :name_key, unique: true

    create_table :redverk_taggings do |t|
      t.integer :issue_id, null: false
      t.integer :tag_id, null: false
    end
    add_index :redverk_taggings, %i[issue_id tag_id], unique: true
    add_index :redverk_taggings, :tag_id
  end
end
