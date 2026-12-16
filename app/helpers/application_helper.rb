module ApplicationHelper
  # Width of the equipment sidebar on large screens, in px: the owner drags
  # it between min and max; the frame of the tree keeps 32 px on each side.
  SIDEBAR_WIDTHS = { min: 240, default: 304, max: 560 }.freeze

  def sidebar_widths
    SIDEBAR_WIDTHS
  end

  # 1248 => "1 248 h"
  def format_hours(hours)
    HourMeterReading.format_hours(hours)
  end
end
