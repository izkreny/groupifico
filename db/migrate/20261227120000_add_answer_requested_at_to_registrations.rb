class AddAnswerRequestedAtToRegistrations < ActiveRecord::Migration[8.1]
  def change
    add_column :registrations, :answer_requested_at, :datetime

    # WHY: 1 is `response_requested`, written as it is stored so a later change to the enum cannot rewrite which rows this fills. Until this column, `updated_at` was the only record of when a request went.
    up_only { execute "UPDATE registrations SET answer_requested_at = updated_at WHERE status = 1" }
  end
end
