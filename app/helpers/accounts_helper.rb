module AccountsHelper
  # Time zones where French-speaking sailors keep their boats, first.
  COMMON_TIME_ZONES = %w[
    Europe/Paris America/Guadeloupe America/Martinique America/Cayenne
    Indian/Reunion Indian/Mayotte Pacific/Noumea Pacific/Tahiti America/Miquelon
    Europe/London Europe/Lisbon Atlantic/Canary Atlantic/Azores
  ].freeze

  # Grouped options for the time zone select. Values are tz identifiers
  # ("Europe/Paris"); labels give today's offset from UTC.
  def time_zone_options(selected)
    common = COMMON_TIME_ZONES.map { |identifier| [ time_zone_label(identifier, t("accounts.time_zones.#{identifier.tr("/", "_")}")), identifier ] }
    others = ActiveSupport::TimeZone.all.map { |zone| zone.tzinfo.identifier }.uniq
    others |= [ selected ] if selected.present? && ActiveSupport::TimeZone[selected]
    others = (others - COMMON_TIME_ZONES).sort_by { |identifier| [ ActiveSupport::TimeZone[identifier].now.utc_offset, identifier ] }

    grouped_options_for_select({
      t("accounts.show.common_time_zones") => common,
      t("accounts.show.other_time_zones") => others.map { |identifier| [ time_zone_label(identifier, identifier.split("/").last.tr("_", " ")), identifier ] }
    }, ActiveSupport::TimeZone[selected.to_s]&.tzinfo&.identifier || selected)
  end

  private
    def time_zone_label(identifier, name)
      offset = ActiveSupport::TimeZone[identifier].now.formatted_offset
      "#{name} (UTC#{offset.tr("-", "−")})"
    end
end
