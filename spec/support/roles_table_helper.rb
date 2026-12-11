# The roles tables' layout as laid out, read by the member page's and the roles page's browser specs alike.
module RolesTableHelper
  # WHY: a roles table as laid out: the heading row's words where it shows, how many cells of a row show, and the line under each row's first cell.
  def roles_layout(table)
    page.evaluate_script(<<~JS)
      (() => {
        const rows = [...document.querySelectorAll("#{table} tbody tr")]
        const head = [...document.querySelectorAll("#{table} thead th")].filter((th) => th.offsetParent).map((th) => th.innerText.trim())
        return { head, columns: [...rows[0].cells].filter((cell) => getComputedStyle(cell).display !== "none").length, lines: rows.map((row) => getComputedStyle(row.cells[0]).borderBottomWidth) }
      })()
    JS
  end
end

RSpec.configure do |config|
  config.include RolesTableHelper, type: :system
end
