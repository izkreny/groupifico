# Waiting for the page to settle before measuring it or pressing on it. A read straight after `visit` can land while the web fonts are still swapping in, before a Stimulus controller has connected and moved what it moves, or while an animation runs, and then measures a layout the reader never sees; a press sent then lands on whatever is under the pointer at that moment.
module SettleHelper
  class Unsettled < StandardError; end

  # WHY: a forced layout first, because a face is only requested once text drawn in it is laid out, so until then the page has no font loading to wait on. Every condition is polled together and then re-read two frames later, because a controller's `connect` or a font's swap can start the next animation or move a row. Only finite animations on the document's clock are waited on, because an endless one, such as a spinner, never finishes, and neither does a scroll-driven one, such as the one daisyUI runs on the root while a sheet is open. Polled rather than awaited through `finished`, because Chromium was seen leaving a hidden dropdown's finished animation with its promise unresolved; a cancelled or paused animation is not running either.
  SETTLED = <<~JAVASCRIPT.freeze
    const [ patience, done ] = arguments;
    const deadline = performance.now() + patience;
    document.body.getBoundingClientRect();

    const waitingOn = () => {
      const fonts = [ ...document.fonts ].filter(face => face.status === "loading").map(face => `${face.family} ${face.weight}`);
      const controllers = window.Stimulus ? [ ...document.querySelectorAll("[data-controller]") ].flatMap(element => element.getAttribute("data-controller").split(/\\s+/).filter(identifier => identifier && !window.Stimulus.getControllerForElementAndIdentifier(element, identifier))) : [ "Stimulus" ];
      const animations = document.getAnimations().filter(animation => animation.timeline === document.timeline && animation.effect.getComputedTiming().endTime !== Infinity && animation.playState === "running").map(animation => animation.animationName || animation.transitionProperty || "an animation");
      return [ [ "fonts", fonts ], [ "controllers", controllers ], [ "animations", animations ] ].filter(([ , names ]) => names.length).map(([ kind, names ]) => `${kind}: ${[ ...new Set(names) ].join(", ")}`);
    };

    (function wait() {
      if (waitingOn().length) {
        if (performance.now() > deadline) done(waitingOn().join("; "));
        else setTimeout(wait, 20);
      } else {
        requestAnimationFrame(() => requestAnimationFrame(() => waitingOn().length ? wait() : done(null)));
      }
    })();
  JAVASCRIPT

  # Waits until no web font is loading, every `data-controller` on the page has connected and no finite animation runs, two frames apart; raises `Unsettled` naming what still was after `within` seconds. WHY: the browser's own timeout by default rather than `default_max_wait_time`, as `spec/support/axe.rb` does, because the suite's 2s ran out under load with every sheet behind one wait.
  def settle(within: page.driver.browser.timeout)
    waiting = using_wait_time(within + 1) { page.evaluate_async_script(SETTLED, within * 1000) }
    raise Unsettled, "The page never settled, still waiting on #{waiting}" if waiting
  end

  # A layout read: the script's value once the page has settled.
  def measure(script, *arguments)
    settled.evaluate_script(script, *arguments)
  end

  # The page once it has settled, for a read off an element: `settled.find(selector).evaluate_script(script)`.
  def settled
    settle
    page
  end
end

RSpec.configure do |config|
  config.include SettleHelper, type: :system
end
