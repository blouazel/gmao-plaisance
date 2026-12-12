module ApplicationHelper
  # 1248 => "1 248 h"
  def format_hours(hours)
    HourMeterReading.format_hours(hours)
  end
end
