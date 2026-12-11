# Pointing and pressing. Under the suite's `:chromium` nothing can hover, as on a phone, so a press there is a finger: the driver's mouse held down sets `:active` and no hover rule applies. `use_a_mouse` switches to the driver `spec/support/cuprite.rb` registers for a pointer that hovers.
module PointerHelper
  CENTRE = <<~JAVASCRIPT.freeze
    (function(selector) {
      const box = document.querySelector(selector).getBoundingClientRect();
      return [ box.x + box.width / 2, box.y + box.height / 2 ];
    })(arguments[0])
  JAVASCRIPT

  # WHY: a pointer sent while a disclosure is still unfolding lands on whatever is under it mid-animation, so every finite animation on the page runs out first; an endless one, such as a spinner, would never finish. Only the document's clock is waited on, because a scroll-driven animation, such as the one daisyUI runs on the root while a sheet is open, never finishes. Polled rather than awaited through `finished`, because Chromium was seen leaving a hidden dropdown's finished animation with its promise unresolved, which held the wait until the script timed out; a cancelled or paused animation is not running either.
  STILL = <<~JAVASCRIPT.freeze
    const done = arguments[arguments.length - 1];
    const finite = document.getAnimations().filter(animation => animation.timeline === document.timeline && animation.effect.getComputedTiming().endTime !== Infinity);

    (function wait() {
      if (finite.some(animation => animation.playState === "running")) setTimeout(wait, 20);
      else done(true);
    })();
  JAVASCRIPT

  # WHY: the CSS transition is waited out through the element's own animations rather than a sleep, and the face is composited on a canvas for the reason `spec/support/contrast.rb` gives.
  FACE = <<~JAVASCRIPT.freeze
    const [ selector, withRim, done ] = arguments;
    const element = document.querySelector(selector);

    Promise.all(element.getAnimations().map(animation => animation.finished)).then(() => {
      #{Contrast::CANVAS}
      #{Contrast::SURFACE}

      context.clearRect(0, 0, 1, 1);
      fill(surface);
      fill(getComputedStyle(element).backgroundColor);
      if (withRim) fill(getComputedStyle(element).borderTopColor);
      done(Array.from(pixel()));
    });
  JAVASCRIPT

  # Call it first: the session cookie `sign_in_as` sets belongs to the driver it was set through.
  def use_a_mouse
    driven_by :chromium_with_a_mouse
  end

  def point_at(selector)
    page.evaluate_async_script(STILL)
    find(selector).hover
  end

  def hold_down(selector)
    page.evaluate_async_script(STILL)
    x, y = page.evaluate_script(CENTRE, selector)
    page.driver.browser.mouse.move(x:, y:).down
  end

  # WHY: a sheet slides or scales in after `showModal()`, and a press sent mid-slide lands on whatever is under the pointer at that moment, so the block's press opens the sheet and the page goes still before anything presses inside it. Every sheet opens through here rather than each opener waiting on its own, because an opener written without the wait raced again.
  def open_sheet
    yield
    find("dialog[open]", match: :first)
    # WHY: the browser's own timeout rather than `default_max_wait_time`, as `spec/support/axe.rb` does, because the suite's 2s ran out under load with every sheet behind this one wait.
    using_wait_time(page.driver.browser.timeout) { page.evaluate_async_script(STILL) }
  end

  # Released where the press began, which is a click.
  def lift
    page.driver.browser.mouse.up
  end

  # Moved off the element before the release, so the press clicks nothing.
  def let_go_elsewhere
    page.driver.browser.mouse.move(x: 0, y: 0).up
  end

  # The face at rest, the face pointed at, then the face pressed with the pointer slid off while it is held, so `:hover` drops and the press is read alone. The press is held, so release it with `let_go_elsewhere`.
  def faces_at_rest_pointed_at_and_pressed(selector)
    page.evaluate_async_script(STILL)
    at_rest = face(selector)
    point_at selector
    pointed_at = face(selector)
    hold_down selector
    page.driver.browser.mouse.move(x: 0, y: 0)
    [ at_rest, pointed_at, face(selector) ]
  end

  # The label's contrast on its face pointed at, then pressed with the pointer still on it. Each `face` read waits out the element's transitions, so the label is read on the settled tint. The press is held, so release it with `let_go_elsewhere`.
  def tinted_label_contrasts(selector)
    point_at selector
    face(selector)
    pointed_at = label_contrast(selector)
    face_pressed(selector)
    [ pointed_at, label_contrast(selector) ]
  end

  # The face under a press that is held, so release it with `lift` or `let_go_elsewhere`.
  def face_pressed(selector)
    hold_down selector
    face(selector)
  end

  # The colour the element's face shows over the surface behind it, once its transitions have run.
  def face(selector)
    page.evaluate_async_script(FACE, selector, false)
  end

  # The colour its border shows, laid over that face, since the background reaches under the border; a border that draws no ring reads the same as the face.
  def rim(selector)
    page.evaluate_async_script(FACE, selector, true)
  end
end

RSpec.configure do |config|
  config.include PointerHelper, type: :system
end
