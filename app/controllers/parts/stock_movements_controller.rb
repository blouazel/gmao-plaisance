# Stock movements entered by hand: a purchase (quantity bought) or an
# inventory (quantity counted, recorded as an adjustment). Consumptions come
# from interventions and are corrected there.
class Parts::StockMovementsController < ApplicationController
  KINDS = %w[ purchase adjustment ].freeze

  before_action :set_part

  def new
    @movement = @part.stock_movements.new(kind: kind_param, occurred_on: Current.user.today)
  end

  def create
    @movement = @part.stock_movements.new(movement_params.merge(kind: kind_param))

    if @part.with_lock { @movement.save }
      redirect_to part_path(@part), notice: t(".success.#{@movement.kind}", quantity: helpers.part_quantity(@movement.quantity.abs, @part.unit))
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    movement = @part.stock_movements.manual.find(params[:id])
    movement.destroy!
    redirect_to part_path(@part), notice: t(".success"), status: :see_other
  end

  private
    def set_part
      @part = Current.user.parts.find(params[:part_id])
    end

    def kind_param
      kind = params.dig(:stock_movement, :kind) || params[:kind]
      KINDS.include?(kind) ? kind : "purchase"
    end

    def movement_params
      attributes = params.expect(stock_movement: [ :quantity, :counted_quantity, :occurred_on ])
      kind_param == "adjustment" ? attributes.except(:quantity) : attributes.except(:counted_quantity)
    end
end
