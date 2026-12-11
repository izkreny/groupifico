# The member a nested route names, for the controllers under `/groups/:group_id/members/:member_id`, found within the group so an id from another group answers 404.
#
# `include MemberScoped` goes where `include GroupScoped` would, and brings it along, which keeps `set_group` ahead of `set_member`.
module MemberScoped
  extend ActiveSupport::Concern
  include GroupScoped

  included do
    before_action :set_member
  end

  private
    def set_member
      @member = @group.members.preloaded.find(params.expect(:member_id))
    end
end
