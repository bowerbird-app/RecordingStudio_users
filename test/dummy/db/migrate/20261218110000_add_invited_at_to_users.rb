class AddInvitedAtToUsers < ActiveRecord::Migration[8.1]
  def up
    return if column_exists?(:users, :invited_at)

    add_column :users, :invited_at, :datetime
  end

  def down
    return unless column_exists?(:users, :invited_at)

    remove_column :users, :invited_at
  end
end
