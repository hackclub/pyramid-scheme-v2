# Configure ActiveStorage models to use nanoid primary keys

# Extend ActiveStorage models with nanoid support
module ActiveStorageNanoidSupport
  extend ActiveSupport::Concern
  
  included do
    before_create :ensure_nanoid_id, unless: :id?
  end
  
  private
  
  def ensure_nanoid_id
    self.id = self.class.connection.select_value("SELECT nanoid_short()") if id.blank?
  end
end

# Apply to ActiveStorage models
Rails.application.config.to_prepare do
  ActiveStorage::Blob.include ActiveStorageNanoidSupport
  ActiveStorage::Attachment.include ActiveStorageNanoidSupport
  ActiveStorage::VariantRecord.include ActiveStorageNanoidSupport
end
