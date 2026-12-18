class AddRememberTokenToUsers < ActiveRecord::Migration[8.1]
  def up
    unless column_exists?(:users, :remember_token)
      add_column :users, :remember_token, :string
    end

    return if index_exists?(:users, :remember_token)

    add_index :users, :remember_token, unique: true
  end

  def down
    if index_exists?(:users, :remember_token)
      remove_index :users, :remember_token
    end

    return unless column_exists?(:users, :remember_token)

    remove_column :users, :remember_token
  end
end
