class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class
  
  # Configure all models to use nanoid primary keys
  self.primary_key = 'id'
  
  # Set up nanoid for new records
  before_create :ensure_nanoid_id, unless: :id?
  
  private
  
  def ensure_nanoid_id
    self.id = self.class.connection.select_value("SELECT nanoid_short()") if id.blank?
  end
end
