# Parts counted by the piece (a filter, an anode) have whole quantities: no
# half filter in stock, in a plan or in an intervention. Liters keep their
# decimals (2,8 L of oil).
#
#   validates_whole_quantity :reorder_threshold, if: :piece?
module WholeQuantity
  extend ActiveSupport::Concern

  def self.whole?(value) = value.nil? || value.to_d.frac.zero?

  class_methods do
    def validates_whole_quantity(*attributes, **options)
      validates_each(*attributes, **options) do |record, attribute, value|
        record.errors.add(attribute, :whole_units) unless WholeQuantity.whole?(value)
      end
    end
  end
end
