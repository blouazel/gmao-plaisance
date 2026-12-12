# Photos, invoices and manuals are private: their URLs (signed, hard to guess)
# only answer to a signed-in user.
Rails.application.config.to_prepare do
  ActiveStorage::BaseController.include ActiveStorageAuthentication
end
