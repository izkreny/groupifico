# Pointing and pressing. Under the suite's `:chromium` nothing can hover, as on a phone, so a press there is a finger: the driver's mouse held down sets `:active` and no hover rule applies. `use_a_mouse` switches to the driver `spec/support/cuprite.rb` registers for a pointer that hovers.
module PointerHelper
  CENTRE = <<~JAVASCRIPT.freeze
    (function(selector) {
      const box = document.querySelector(selector).getBoundingClientRect();
      return [ box.x + box.width / 2, box.y + box.height / 2 ];
    })(arguments[0])
  JAVASCRIPT

  # WHY: the CSS transition is waited out through the element's own animations rather than a sleep, and the face is composited on a canvas for the reason `spec/support/contrast.rb` gives.
  FACE = <<~JAVASCRIPT.freeze
    const [ selector, done ] = arguments;
    const element = document.querySelector(selector);

    Promise.all(element.getAnimations().map(animation => animation.finished)).then(() => {
      #{Contrast::CANVAS}
      #{Contrast::SURFACE}

      context.clearRect(0, 0, 1, 1);
      fill(surface);
      fill(getComputedStyle(element).backgroundColor);
      done(Array.from(pixel()));
    });
  JAVASCRIPT

  # Call it first: the session cookie `sign_in_as` sets belongs to the driver it was set through.
  def use_a_mouse
    driven_by :chromium_with_a_mouse
  end

  def hold_down(selector)
    x, y = page.evaluate_script(CENTRE, selector)
    page.driver.browser.mouse.move(x:, y:).down
  end

  # Released where the press began, which is a click.
  def lift
    page.driver.browser.mouse.up
  end

  # Moved off the element before the release, so the press clicks nothing.
  def let_go_elsewhere
    page.driver.browser.mouse.move(x: 0, y: 0).up
  end

  # The face pointed at, then pressed with the pointer still on it, which is how a mouse presses. The press is held, so release it with `let_go_elsewhere`.
  def faces_pointed_at_and_pressed(selector)
    find(selector).hover
    pointed_at = face(selector)
    hold_down selector
    [ pointed_at, face(selector) ]
  end

  # The colour the element's face shows over the surface behind it, once its transitions have run.
  def face(selector)
    page.evaluate_async_script(FACE, selector)
  end
end

RSpec.configure do |config|
  config.include PointerHelper, type: :system
end
