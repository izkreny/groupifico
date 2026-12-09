module ViewportHelper
  # The widths the shell's one breakpoint separates: the column caps at 640px and the tabs move
  # from the dock into the header there. The driver's own window is 1400 wide, which is the desktop
  # side, so a spec asserting either placement has to say which side it is on.
  MOBILE  = [ 390, 844 ].freeze
  DESKTOP = [ 1400, 1400 ].freeze

  # State the width in the example rather than leaning on the driver reset, so a pair of examples
  # passes under the random order `spec/spec_helper.rb` configures.
  def resize_to(viewport)
    page.current_window.resize_to(*viewport)
  end

  # Whether text is cut off by `truncate` is geometry rather than markup: the element carries the
  # whole string either way, so only the browser can answer it.
  def truncated?(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector("#{selector}");
        return el.scrollWidth > el.clientWidth + 1;
      })()
    JS
  end

  # Whether text is cut off by a `line-clamp`, and how many lines it shows, for the same reason: the element carries the whole string either way.
  def clamped_lines(selector)
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector("#{selector}");
        const lines = Math.round(el.clientHeight / parseFloat(getComputedStyle(el).lineHeight));
        return el.scrollHeight > el.clientHeight + 1 ? lines : null;
      })()
    JS
  end

  # The gap in px between where text actually ends and the next element begins. Measured off a
  # `Range` over the text rather than off its element's box, because a flex `gap` holds two boxes
  # the same distance apart however wide they are: a box stretched past its own text leaves the
  # reader a hole and the box measurement none. `truncated?` cannot see it either, since
  # `scrollWidth > clientWidth` is false whether a box hugs its text or stretches past it.
  def gap_after_text(text_selector, next_selector)
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector("#{text_selector}");
        const range = document.createRange();
        range.selectNodeContents(el);
        const text = range.getBoundingClientRect();
        const next = document.querySelector("#{next_selector}").getBoundingClientRect();
        return Math.round(next.left - text.right);
      })()
    JS
  end

  # How far past the viewport the page can be scrolled sideways, in px, and 0 for a page that fits.
  # Read off `documentElement` rather than off any element, which is the whole point: a nowrap
  # flex item keeps a box inside the column while its text runs past the screen, so every box
  # measurement above reports the page as clean and only the document's own scroll width knows.
  # Measured on #245, where daisyUI's `label` on a sentence overflowed 390px by 79px.
  def horizontal_overflow
    page.evaluate_script("document.documentElement.scrollWidth - document.documentElement.clientWidth")
  end

  # The px between an element's right edge and the right inner edge of its container - 0 where the
  # element sits at the end of the row. Neither measurement above answers this: remove the slack
  # that pushes the element there and every gap in the row stays what it was while the whole group
  # packs left.
  def gap_to_row_end(selector, container_selector)
    page.evaluate_script(<<~JS)
      (() => {
        const el = document.querySelector("#{selector}").getBoundingClientRect();
        const box = document.querySelector("#{container_selector}");
        const rect = box.getBoundingClientRect();
        const pad = parseFloat(getComputedStyle(box).paddingRight);
        return Math.round(rect.right - pad - el.right);
      })()
    JS
  end

  # The form's button row, found from its primary button rather than its classes, so the reading holds whatever the row is built from.
  def form_actions_layout
    layout_of(%([...document.querySelector("main form .btn-primary[type=submit]").parentElement.children]))
  end

  # The open sheet's button row, read as `form_actions_layout` reads a form's.
  def sheet_actions_layout
    layout_of(%([...document.querySelectorAll("dialog[open] .modal-action .btn")]))
  end

  # A row of buttons as the reader sees it: each button's label and rendered width in whole px, top to bottom and then left to right, plus how many lines the row takes. `buttons` is the JS expression that finds them, reading `arguments` where the caller passes any. Read off the boxes because a row's order and its stacking are both CSS, so the markup's order says nothing about either.
  def layout_of(buttons, *arguments)
    page.evaluate_script(<<~JS, *arguments)
      (buttons => {
        const boxes = buttons.map(button => {
          const rect = button.getBoundingClientRect();
          return { label: button.textContent.trim(), top: Math.round(rect.top), left: Math.round(rect.left), width: Math.round(rect.width) };
        }).sort((a, b) => a.top - b.top || a.left - b.left);
        return { buttons: boxes.map(box => [ box.label, box.width ]), lines: new Set(boxes.map(box => box.top)).size };
      })(#{buttons})
    JS
  end

  # An element's rendered width in whole px, for comparing a control against the column it should span.
  def width_of(selector)
    page.evaluate_script("Math.round(document.querySelector(arguments[0]).getBoundingClientRect().width)", selector)
  end

  # The px between one element's right edge and the next one's left edge, box to box. A trimmed name is measured this way, since its box ends where the trim clips it, with the ellipsis drawn inside, while `gap_after_text`'s `Range` reaches on over the clipped text.
  def gap_between(left_selector, right_selector)
    page.evaluate_script("((left, right) => Math.round(right.left - left.right))(...[ arguments[0], arguments[1] ].map(selector => document.querySelector(selector).getBoundingClientRect()))", left_selector, right_selector)
  end
end
