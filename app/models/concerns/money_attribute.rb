# Amounts are stored in cents (integer, EUR) and typed in euros:
#
#   money_attribute :labor_cost   # reads and writes labor_cost_cents
#
#   intervention.labor_cost = "120,50"
#   intervention.labor_cost_cents # => 12050
#   intervention.labor_cost       # => "120,50"
#
# A value that is not an amount keeps what was typed and makes the record invalid.
module MoneyAttribute
  extend ActiveSupport::Concern

  AMOUNT = /\A(\d+)(?:[.,](\d{1,2}))?\z/

  # "1 250,5 €" => 125050, "" => nil, "abc" => :invalid
  def self.parse_cents(value)
    text = value.to_s.gsub(/[[:space:]€]/, "")
    return if text.empty?

    match = AMOUNT.match(text) or return :invalid
    match[1].to_i * 100 + match[2].to_s.ljust(2, "0").to_i
  end

  class_methods do
    def money_attribute(name)
      cents = :"#{name}_cents"

      define_method(name) do
        typed = instance_variable_get(:"@#{name}_typed")
        return typed if typed

        amount = public_send(cents) or return
        format("%d,%02d", amount / 100, amount % 100)
      end

      define_method(:"#{name}=") do |value|
        parsed = MoneyAttribute.parse_cents(value)
        instance_variable_set(:"@#{name}_typed", parsed == :invalid ? value.to_s : nil)
        public_send(:"#{cents}=", parsed) unless parsed == :invalid
      end

      validate do
        errors.add(name, :not_an_amount) if instance_variable_get(:"@#{name}_typed")
      end
      validates cents, numericality: { only_integer: true, greater_than_or_equal_to: 0, less_than: 100_000_000_00 }, allow_nil: true
    end
  end
end
