# Rules on uploaded files, checked before anything is stored:
#
#   attachment_rules :photos, content_types: AttachmentRules::IMAGES, max_count: 12
#
# Each file must be of an accepted type and at most MAX_SIZE.
module AttachmentRules
  extend ActiveSupport::Concern

  IMAGES = %w[ image/jpeg image/png image/webp image/heic image/heif ].freeze
  DOCUMENTS = (IMAGES + %w[ application/pdf ]).freeze
  MAX_SIZE = 20.megabytes

  class_methods do
    def attachment_rules(name, content_types:, max_count: nil)
      validate do
        attached = public_send(name)
        attachments = attached.respond_to?(:attachments) ? attached.attachments : Array(attached.attachment)
        files = attachments.map(&:blob).compact
        files.each do |blob|
          errors.add(name, :content_type, filename: blob.filename.to_s) unless content_types.include?(blob.content_type)
          errors.add(name, :too_big, filename: blob.filename.to_s, size: MAX_SIZE / 1.megabyte) if blob.byte_size > MAX_SIZE
        end
        errors.add(name, :too_many, count: max_count) if max_count && files.size > max_count
      end
    end

    # A remove_<name> checkbox: ticked, the file is removed on save (unless a new one is given).
    def removable_attachment(name)
      attribute :"remove_#{name}", :boolean, default: false
      before_save -> { public_send(:"#{name}=", nil) },
        if: -> { public_send(:"remove_#{name}") && public_send(name).attached? && !attachment_changes.key?(name.to_s) }
    end
  end
end
