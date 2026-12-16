# The compositing and the WCAG arithmetic both contrast measurements in this suite need, in one
# home so a correction to either lands once. `PaintMatcher` asks what an element's own background
# paints against its surface; `ContrastHelper` asks what an element's text reaches once the opacity
# it inherits is folded in, which is the step axe skips.
#
# The compositing is done by filling a 1x1 canvas rather than by parsing a colour string, and that
# is the whole trick. `getComputedStyle` reports a translucent fill uncomposited, so a ratio read
# straight off it describes a colour nobody sees; and this application's palette resolves to
# `oklch(...)`, which any `rgb()`-shaped parser reads as three unrelated numbers. Handing the
# string to `fillStyle` makes the browser do the conversion and the alpha blend, and the pixel that
# comes back is the one a person is looking at.
module Contrast
  # A canvas, a filler that clears the previous colour first, and a pixel reader. The double
  # assignment in `fill` is what makes an invalid or transparent colour land as transparent rather
  # than as whatever was there before.
  CANVAS = <<~JAVASCRIPT.freeze
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = 1;
    const context = canvas.getContext("2d", { willReadFrequently: true });

    const fill = (colour) => {
      context.fillStyle = "rgba(0, 0, 0, 0)";
      context.fillStyle = colour;
      context.fillRect(0, 0, 1, 1);
    };

    const pixel = () => context.getImageData(0, 0, 1, 1).data;
  JAVASCRIPT

  # `document.body` is transparent in this application, and filling a cleared canvas with a
  # transparent colour leaves alpha at zero rather than inheriting anything, which is what the walk
  # is for: the surface is the first ancestor that paints something opaque.
  SURFACE = <<~JAVASCRIPT.freeze
    const opaque = (colour) => {
      context.clearRect(0, 0, 1, 1);
      fill(colour);
      return pixel()[3] === 255;
    };

    let surface = "rgb(255, 255, 255)";
    for (let node = element.parentElement; node; node = node.parentElement) {
      const colour = getComputedStyle(node).backgroundColor;
      if (opaque(colour)) { surface = colour; break; }
    }
  JAVASCRIPT

  # WCAG 2.1's relative luminance, and the ratio built from two of them.
  LUMINANCE = <<~JAVASCRIPT.freeze
    const luminance = ([ red, green, blue ]) => {
      const channel = (value) => {
        const ratio = value / 255;
        return ratio <= 0.03928 ? ratio / 12.92 : Math.pow((ratio + 0.055) / 1.055, 2.4);
      };
      return 0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue);
    };

    const ratio = (one, other) => {
      const lighter = Math.max(luminance(one), luminance(other));
      const darker = Math.min(luminance(one), luminance(other));
      return (lighter + 0.05) / (darker + 0.05);
    };
  JAVASCRIPT
end

# What an element's text actually reaches, with every ancestor's `opacity` folded into its colour
# before the comparison. axe-core does not composite an ancestor's opacity into its colour-contrast
# rule - watched passing at `opacity-10`, which is unreadable - so a dimmed row needs measuring
# rather than asserting.
module ContrastHelper
  # The ratio WCAG 2.1 AA asks of normal text, which is what `spec/support/axe.rb` enforces
  # everywhere it can see.
  WCAG_AA = 4.5

  # The ratio WCAG 2.1 SC 1.4.11 asks of a control that says itself by a glyph alone, which axe does
  # not check: an icon-only ghost button has no face for `paint` to read, so its glyph is the claim.
  WCAG_NON_TEXT = 3

  # The selector travels as an argument rather than interpolated into the source, exactly as
  # `PaintMatcher::SCRIPT` passes its own: interpolation closes the JavaScript string literal on the
  # first double quote a selector carries, which every attribute selector does.
  def text_contrast(selector)
    ink_contrast(selector, "color")
  end

  # WHY: axe does not measure a control's boundary, and on an unticked box that line is all SC 1.4.11's 3:1 can be asked of. The top edge stands for the whole border, which is one colour on every control this suite measures.
  def border_contrast(selector)
    ink_contrast(selector, "borderTopColor")
  end

  # The property travels as an argument for the reason the selector does.
  def ink_contrast(selector, property)
    page.evaluate_script(<<~JAVASCRIPT, selector, property)
      (function(selector, property) {
        const element = document.querySelector(selector);
        if (!element) return null;

        #{Contrast::CANVAS}
        #{Contrast::SURFACE}
        #{Contrast::LUMINANCE}

        let alpha = 1;
        for (let node = element; node; node = node.parentElement) {
          alpha *= parseFloat(getComputedStyle(node).opacity);
        }

        context.clearRect(0, 0, 1, 1);
        fill(surface);
        const beneath = Array.from(pixel());

        context.clearRect(0, 0, 1, 1);
        fill(getComputedStyle(element)[property]);
        const ink = Array.from(pixel());
        alpha *= ink[3] / 255;

        const blended = ink.slice(0, 3).map((value, index) => value * alpha + beneath[index] * (1 - alpha));

        return ratio(blended, beneath);
      })(arguments[0], arguments[1])
    JAVASCRIPT
  end

  # WHY: an icon button's glyph on the face a hover or press tints, with the ink laid over that face, because `label_contrast` reads the ink as it is and so overstates a translucent one such as `text-icon-muted`.
  def glyph_contrast(selector)
    page.evaluate_script(<<~JAVASCRIPT, selector)
      (function(selector) {
        const element = document.querySelector(selector);
        if (!element) return null;

        #{Contrast::CANVAS}
        #{Contrast::SURFACE}
        #{Contrast::LUMINANCE}

        context.clearRect(0, 0, 1, 1);
        fill(surface);
        fill(getComputedStyle(element).backgroundColor);
        const face = Array.from(pixel());

        fill(getComputedStyle(element).color);
        const ink = Array.from(pixel());

        return ratio(ink, face);
      })(arguments[0])
    JAVASCRIPT
  end

  # WHY: `text_contrast` measures against the first opaque ancestor, which for a filled control whose
  # label is its own text is the surface around it rather than its face, and axe returns such a
  # control as incomplete rather than measured, because every daisyUI `btn` carries a noise image.
  def label_contrast(selector)
    page.evaluate_script(<<~JAVASCRIPT, selector)
      (function(selector) {
        const element = document.querySelector(selector);
        if (!element) return null;

        #{Contrast::CANVAS}
        #{Contrast::SURFACE}
        #{Contrast::LUMINANCE}

        context.clearRect(0, 0, 1, 1);
        fill(surface);
        fill(getComputedStyle(element).backgroundColor);
        const face = Array.from(pixel());

        context.clearRect(0, 0, 1, 1);
        fill(getComputedStyle(element).color);
        const ink = Array.from(pixel());

        return ratio(ink, face);
      })(arguments[0])
    JAVASCRIPT
  end

  # The contrast between two colours already read as pixels, such as a face at rest and the same face pressed.
  def face_contrast(one, other)
    page.evaluate_script(<<~JAVASCRIPT, one, other)
      (function(one, other) {
        #{Contrast::LUMINANCE}

        return ratio(one, other);
      })(arguments[0], arguments[1])
    JAVASCRIPT
  end

  # WHY: a labelled button's icon on that button's face, because `glyph_contrast` on the icon itself would composite over the nearest opaque surface, and a ghost button's tint is translucent, so it would be skipped.
  def icon_contrast(selector)
    page.evaluate_script(<<~JAVASCRIPT, selector)
      (function(selector) {
        const element = document.querySelector(selector);
        if (!element) return null;

        #{Contrast::CANVAS}
        #{Contrast::SURFACE}
        #{Contrast::LUMINANCE}

        context.clearRect(0, 0, 1, 1);
        fill(surface);
        fill(getComputedStyle(element).backgroundColor);
        const face = Array.from(pixel());

        fill(getComputedStyle(element.querySelector("svg")).color);
        const ink = Array.from(pixel());

        return ratio(ink, face);
      })(arguments[0])
    JAVASCRIPT
  end
end

RSpec.configure do |config|
  config.include ContrastHelper, type: :system
end
