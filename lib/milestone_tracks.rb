require "json"
require "open3"

# Keeps the numbered checkbox lines of a milestone's description in line with the issues they name: a closed issue's box ticked, an open one's unticked, and a closed issue with no line added under the done section.
module MilestoneTracks
  TRACK_HEADING = /^## Track /
  DONE_HEADING = "## Done outside the tracks".freeze
  DONE_HEADING_ROW = /\A#{Regexp.escape(DONE_HEADING)}\s*\z/
  ITEM = /\A- \[[ x]\] (?<position>\d+)\. #(?<number>\d+)(?!\d)/

  class Error < StandardError; end

  Issue = Data.define(:number, :title, :closed)

  # One description's text, and what it becomes once every box matches its issue.
  class Description
    def initialize(text)
      @text = text
    end

    def reconcile(issues)
      return @text unless @text.match?(TRACK_HEADING)

      rows = @text.lines.map { tick(it, issues) }
      unlisted = issues.select(&:closed).reject { listed?(rows, it) }.sort_by(&:number)
      append_done(rows, unlisted) if unlisted.any?
      rows.join
    end

    private
      def tick(row, issues)
        number = item_number(row) or return row
        issue = issues.find { it.number == number } or return row

        row.sub(/\A- \[[ x]\]/, issue.closed ? "- [x]" : "- [ ]")
      end

      def listed?(rows, issue)
        rows.any? { item_number(it) == issue.number }
      end

      def item_number(row)
        ITEM.match(row)&.then { Integer(it[:number]) }
      end

      def append_done(rows, issues)
        heading = rows.index { DONE_HEADING_ROW.match?(it) } || add_done_heading(rows)
        section_end = (heading + 1...rows.size).find { rows[it].start_with?("## ") } || rows.size
        items = (heading + 1...section_end).select { ITEM.match?(rows[it]) }
        last_position = items.map { Integer(ITEM.match(rows[it])[:position]) }.max || 0

        added = issues.each.with_index(last_position + 1).map { |issue, position| "- [x] #{position}. ##{issue.number} #{issue.title}" }
        insert_after(rows, items.last || heading, added)
      end

      def add_done_heading(rows)
        last_text = rows.rindex { !it.strip.empty? }
        insert_after(rows, last_text, [ "", DONE_HEADING ])
        last_text + 2
      end

      def insert_after(rows, index, texts)
        row = rows[index]
        ending = row[/\r?\n\z/] || @text[/\r?\n/]
        added = texts.map { "#{it}#{ending}" }
        # WHY: only the text's last row can lack an ending, and a text that ended without one still does after the rows added below it.
        unless row.end_with?("\n")
          rows[index] = "#{row}#{ending}"
          added[-1] = added.last.chomp
        end
        rows.insert(index + 1, *added)
      end
  end

  # A milestone on GitHub, read and written through the `gh` command line.
  class Milestone
    def initialize(repository:, number:)
      @path = "repos/#{repository}/milestones/#{number}"
      @issues_path = "repos/#{repository}/issues?milestone=#{number}&state=all&per_page=100"
    end

    def reconcile
      text = JSON.parse(gh("api", @path)).fetch("description") || ""
      reconciled = Description.new(text).reconcile(issues)
      gh("api", "--method", "PATCH", @path, "-f", "description=#{reconciled}") unless reconciled == text
      reconciled != text
    end

    private
      def issues
        gh("api", "--paginate", @issues_path, "--jq", ".[] | {number, title, state, pull_request}")
          .each_line.map { JSON.parse(it) }
          .reject { it["pull_request"] }
          .map { Issue.new(number: it.fetch("number"), title: it.fetch("title"), closed: it.fetch("state") == "closed") }
      end

      def gh(*arguments)
        output, error, status = Open3.capture3("gh", *arguments)
        raise Error, "gh #{arguments.first(3).join(" ")} failed: #{error.strip}" unless status.success?

        output
      end
  end
end
