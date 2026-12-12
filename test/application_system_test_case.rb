require "test_helper"
require "capybara/selenium/driver"
require "capybara/selenium/driver_specializations/chrome_driver"

# Recent Chrome rejects the wildcard origin that Capybara 3.40 sends to
# Storage.clearDataForOrigin when resetting a session. Fall back to clearing
# cookies, then storage for the test server's origin only.
module ChromeStorageResetFallback
  def execute_cdp(cmd, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    raise unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"

    super("Network.clearBrowserCookies")
    super(cmd, params.merge(origin: Capybara.current_session.server.base_url))
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeStorageResetFallback)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  # After signing in, Chrome's password manager opens a "save password" or
  # "password found in a data breach" bubble that swallows every later key
  # press: the fixtures use the password "password". Turn it off.
  QUIET_PASSWORD_MANAGER = lambda do |options|
    options.add_preference("credentials_enable_service", false)
    options.add_preference("profile.password_manager_enabled", false)
    options.add_preference("profile.password_manager_leak_detection", false)
    options.add_argument("--disable-features=PasswordLeakDetection,PasswordManagerOnboarding")
  end

  # SELENIUM_REMOTE_URL lets the tests drive a chromedriver running outside
  # this process (e.g. Ruby in a container, Chrome on the host).
  if ENV["SELENIUM_REMOTE_URL"]
    driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ],
      options: { browser: :remote, url: ENV["SELENIUM_REMOTE_URL"] }, &QUIET_PASSWORD_MANAGER
  else
    driven_by :selenium, using: :headless_chrome, screen_size: [ 390, 844 ], &QUIET_PASSWORD_MANAGER
  end
end
