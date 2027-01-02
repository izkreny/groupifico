class MakeUnansweredTheStartingAnswer < ActiveRecord::Migration[8.1]
  # WHY: written as the integers are stored, so a later change to the enum cannot rewrite which rows this moves: 0 was `reserved` and is `unanswered`, and 1 was `response_requested`. `AddAnswerRequestedAtToRegistrations` already gave every requested row its time.
  def up
    execute "UPDATE registrations SET answer = 0 WHERE answer = 1"
  end

  def down
    execute "UPDATE registrations SET answer = 1 WHERE answer = 0 AND answer_requested_at IS NOT NULL"
  end
end
