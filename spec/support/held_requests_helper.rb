# Holding the page's requests unanswered, so a spec can see the page as it stands before a font or a module arrives, the order a loaded machine produces at random.
module HeldRequestsHelper
  # Opens `path` with every request whose URL matches the `pattern` glob held, and returns the held requests for `release`. It navigates by script, because `visit` waits for every connection to finish and would wait out the hold; the cache is off, because a file the browser kept from an earlier page never reaches the interception.
  def visit_holding(pattern, path)
    held = hold(pattern)
    page.execute_script("location.href = arguments[0]", "#{Capybara.current_session.server.base_url}#{path}")
    expect(page).to have_current_path(path)
    held
  end

  # Holds every request from here on whose URL matches the `pattern` glob, and returns the held requests for `release`.
  def hold(pattern)
    held = Queue.new
    browser = page.driver.browser
    browser.page.command("Network.setCacheDisabled", cacheDisabled: true)
    browser.network.intercept(pattern:)
    browser.on(:request) do |request|
      next unless File.fnmatch?(pattern, request.url)

      # WHY: a request no handler marks is continued by Ferrum's chain, so the status is what holds it; `continue` answers it later.
      request.status = :held
      held << request
    end
    held
  end

  def release(held)
    held.pop.continue until held.empty?
  end

  # Fails every held request, as a dropped connection would.
  def fail_all(held)
    held.pop.abort until held.empty?
  end
end

RSpec.configure do |config|
  config.include HeldRequestsHelper, type: :system
end
