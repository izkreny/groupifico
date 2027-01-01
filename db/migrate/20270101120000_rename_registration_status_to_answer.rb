class RenameRegistrationStatusToAnswer < ActiveRecord::Migration[8.1]
  def change
    rename_column :registrations, :status, :answer
  end
end
