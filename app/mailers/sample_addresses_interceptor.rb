# Drops every recipient outside the domain the sample users are seeded with, so demo's public /mailbin only ever shows sample addresses, never one a visitor typed into an invitation.
class SampleAddressesInterceptor
  DOMAIN = "example.com"

  class << self
    def delivering_email(message)
      message.to  = sample(message.to)
      message.cc  = sample(message.cc)
      message.bcc = sample(message.bcc)

      message.perform_deliveries = false if [ message.to, message.cc, message.bcc ].all?(&:blank?)
    end

    private
      def sample(addresses)
        Array(addresses).select { it.downcase.end_with?("@#{DOMAIN}") }
      end
  end
end
