# CSV downloads of the account's data (see User::Export).
class Account::ExportsController < ApplicationController
  def show
    export = User::Export.new(Current.user, params[:id])
    send_data export.to_csv, filename: export.filename, type: "text/csv; charset=utf-8"
  end
end
