# A group must keep an owner, which Member and Role enforce with `throw :abort`. It surfaces as RecordNotDestroyed from either end - removing the last owner on `MembersController`, or revoking their role on `Members::RolesController`, which destroys the row without the member being touched - and it is a refusal the acting member can act on rather than a fault, so it gets a message instead of a 500.
module OwnerlessGroupRefusal
  extend ActiveSupport::Concern

  included do
    rescue_from ActiveRecord::RecordNotDestroyed, with: :refuse_ownerless_group
  end

  private
    def refuse_ownerless_group
      redirect_to group_member_path(@group, @member),
        alert: "A group must always have an owner.",
        status: :see_other
    end
end
