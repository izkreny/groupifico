module AlertsHelper
  # WHY: whole class names rather than an `alert-#{…}` built from the kind, because Tailwind compiles only the names it finds written out.
  ALERT_CLASSES = { success: "alert-success", info: "alert-info", warning: "alert-warning", error: "alert-error" }.freeze

  def alert_class(kind) = ALERT_CLASSES.fetch(kind)
end
