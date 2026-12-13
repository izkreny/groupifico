# Waiting for the page to settle before measuring it. A read straight after `visit` can land while the web fonts are still swapping in, before a Stimulus controller has connected and moved what it moves, or while an animation runs, and then measures a layout the reader never sees.
module SettleHelper
  class Unsettled < StandardError; end

  # WHY: a forced layout first, because a face is only requested once text drawn in it is laid out, so until then the page has no font loading to wait on. Every condition is polled together and then re-read two frames later, because a controller's `connect` or a font's swap can start the next animation or move a row.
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

  # Waits until no web font is loading, every `data-controller` on the page has connected and no finite animation runs, two frames apart; raises `Unsettled` naming what still was after `within` seconds. The browser's own timeout by default rather than `default_max_wait_time`, for the reason `PointerHelper#open_sheet` gives.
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
