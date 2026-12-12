class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAILER_FROM", "GMAO Plaisance <no-reply@gmao-plaisance.local>")
  layout "mailer"
end
