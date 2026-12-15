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

  # WHY: headless Chromium does not run Android's long-press gesture, so a press is dispatched as the events Chrome on Android sends, as read in Chromium's source: `pointerdown`, then for a held press `contextmenu` where a tap would click, then `pointerup`. A press that is not held clicks. It answers how many submits the press started and whether the page let the menu open.
  PRESS = <<~JAVASCRIPT.freeze
    (function(button, pointerType, held) {
      let submits = 0;
      const count = () => submits++;
      document.addEventListener("submit", count, true);

      const pointer = { bubbles: true, cancelable: true, isPrimary: true, pointerType };
      button.dispatchEvent(new PointerEvent("pointerdown", pointer));
      const menuOpens = held ? button.dispatchEvent(new PointerEvent("contextmenu", pointer)) : null;
      button.dispatchEvent(new PointerEvent("pointerup", pointer));
      if (!held) button.click();

      document.removeEventListener("submit", count, true);
      return { submits, menu_opens: menuOpens };
    })(arguments[0], arguments[1], arguments[2])
  JAVASCRIPT

  # A finger held on the button past Android's long-press timeout, then lifted.
  def long_press(button)
    press(button, pointer: "touch", held: true)
  end

  # A finger on the button and straight off it.
  def tap_with_a_finger(button)
    press(button, pointer: "touch", held: false)
  end

  def right_click(button)
    press(button, pointer: "mouse", held: true)
  end

  # Call it first: the session cookie `sign_in_as` sets belongs to the driver it was set through.
  def use_a_mouse
    driven_by :chromium_with_a_mouse
  end

  def point_at(selector)
    settle
    find(selector).hover
  end

  def hold_down(selector)
    settle
    x, y = page.evaluate_script(CENTRE, selector)
    page.driver.browser.mouse.move(x:, y:).down
  end

  # WHY: a sheet slides or scales in after `showModal()`, and a press sent mid-slide lands on whatever is under the pointer at that moment, so the block's press opens the sheet and the page goes still before anything presses inside it. Every sheet opens through here rather than each opener waiting on its own, because an opener written without the wait raced again.
  def open_sheet
    yield
    find("dialog[open]", match: :first)
    settle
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
    settle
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

  private

  def press(button, pointer:, held:)
    settle
    page.evaluate_script(PRESS, button, pointer, held).symbolize_keys
  end
end

RSpec.configure do |config|
  config.include PointerHelper, type: :system
end
