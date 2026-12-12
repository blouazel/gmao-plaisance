# Uploaded files in strong parameters. An empty file field means "no change":
# it never removes a file already attached. New files of a has_many_attached
# are added to the existing ones instead of replacing them.
module AttachmentParams
  extend ActiveSupport::Concern

  private
    def keep_attachments(record, attributes, one: [], many: [])
      Array(one).each { |name| attributes.delete(name) if attributes[name].blank? }
      Array(many).each do |name|
        files = Array(attributes.delete(name)).compact_blank
        attributes[name] = record.public_send(name).blobs.map(&:signed_id) + files if files.any?
      end
      attributes
    end
end
