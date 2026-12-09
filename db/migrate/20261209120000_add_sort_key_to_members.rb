class AddSortKeyToMembers < ActiveRecord::Migration[8.1]
  # WHY: nullable and not backfilled here, because a key is made in Ruby by ICU and this repository's migrations backfill in SQL so a later model change cannot rewrite them; `bin/rails members:rekey` fills it after the deploy.
  def change
    add_column :members, :sort_key, :binary
    add_column :members, :sort_key_icu_version, :string
    add_index :members, [ :sort_key, :id ]
  end
end
