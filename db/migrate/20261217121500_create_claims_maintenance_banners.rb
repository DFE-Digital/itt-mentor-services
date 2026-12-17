class CreateClaimsMaintenanceBanners < ActiveRecord::Migration[8.1]
  def change
    create_table :maintenance_banners, id: :uuid do |t|
      t.boolean :singleton, null: false, default: true
      t.boolean :enabled, null: false, default: false
      t.string :title
      t.text :body

      t.timestamps
    end

    add_index :maintenance_banners, :singleton, unique: true
    add_check_constraint :maintenance_banners, "singleton = true", name: "maintenance_banners_singleton"
  end
end
