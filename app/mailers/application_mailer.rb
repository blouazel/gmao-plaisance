class ApplicationMailer < ActionMailer::Base
  # MAILER_FROM: a bare address, verified as a sender in Brevo (see docs/deploiement-pi.md).
  default from: -> { email_address_with_name(ENV["MAILER_FROM"].presence || "no-reply@gmao-plaisance.local", I18n.t("app.name")) }
  layout "mailer"
end
