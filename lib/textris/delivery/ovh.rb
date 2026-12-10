# frozen_string_literal: true

require 'textris/delivery/base'
require_relative 'ovh/configuration'

module Textris
  module Delivery
    # Delivery class for sending SMS via OVH API.
    #
    # This class integrates with the Textris gem to provide SMS delivery
    # through OVH's SMS API. It handles authentication, request signing,
    # and message delivery.
    #
    # @example Configuration via initializer
    #   # config/initializers/textris_ovh.rb
    #   Textris::Delivery::Ovh.configure do |config|
    #     config.service_name = 'sms-xxxxx'
    #     config.application_key = 'your_app_key'
    #     config.application_secret = 'your_app_secret'
    #     config.consumer_key = 'your_consumer_key'
    #   end
    #
    # @example Configuration via environment variables
    #   # OVH_SMS_SERVICE_NAME=sms-xxxxx
    #   # OVH_SMS_APPLICATION_KEY=your_app_key
    #   # OVH_SMS_APPLICATION_SECRET=your_app_secret
    #   # OVH_SMS_CONSUMER_KEY=your_consumer_key
    #
    # @see https://api.ovh.com/console/#/sms OVH SMS API Documentation
    class Ovh < Base
      extend Configuration

      require 'active_support/notifications'
      require 'digest'
      require 'faraday'
      require 'json'

      # @return [String] Base URL for OVH European API
      API_URL = 'https://eu.api.ovh.com'

      # @return [String] API version used for requests
      API_VERSION = '1.0'

      # Raised when OVH refuses a request, with its status and message.
      class Error < StandardError
        # @return [Integer] The HTTP status OVH answered
        attr_reader :status

        # @return [String] The message OVH gave for its refusal
        attr_reader :reason

        # @param status [Integer] The HTTP status OVH answered
        # @param reason [String] The message OVH gave for its refusal
        def initialize(status, reason)
          @status = status
          @reason = reason
          super("OVH answered #{status}: #{reason}")
        end
      end

      # Delivers an SMS message to the specified phone number.
      #
      # Instruments +deliver.textris_ovh+ with the delivered +:message+ and the
      # OVH job +:ids+, since Textris::Message#deliver discards this return value.
      # A refused message raises and instruments nothing.
      #
      # @param to_phone [String] The recipient's phone number
      # @return [Hash] The parsed JSON response from the OVH API
      # @raise [Error] When OVH refuses the message
      def deliver(to_phone)
        send_sms(
          message: message.content,
          receivers: [Textris::PhoneFormatter.format(to_phone)],
          sender: Textris::PhoneFormatter.format(message.from),
          noStopClause: true
        ).tap { |response| ActiveSupport::Notifications.instrument('deliver.textris_ovh', message:, ids: response['ids']) }
      end

      private

      # Returns the Faraday HTTP connection instance.
      #
      # @return [Faraday::Connection] Memoized connection to OVH API
      def conn
        @conn ||= Faraday.new(url: API_URL)
      end

      # Executes an authenticated API request to OVH.
      #
      # Builds the request with proper OVH authentication headers including
      # the cryptographic signature required by the API.
      #
      # @param path [String] The API endpoint path (without version prefix)
      # @param params [Hash] Request parameters
      # @option params [Symbol] :method The HTTP method (:get, :post, etc.)
      # @option params [Hash] :query The request body to send as JSON
      # @return [Hash] The parsed JSON response
      # @raise [Error] When OVH answers with an error status
      def query(path, **params)
        query = params[:query].to_json
        signature, timestamp = signature_timestamp(
          method: params[:method].to_s.upcase,
          url: path,
          query: query
        )
        headers = {
          'X-Ovh-Application' => self.class.application_key,
          'X-Ovh-Consumer' => self.class.consumer_key,
          'X-Ovh-Signature' => signature,
          'X-Ovh-Timestamp' => timestamp,
          'Content-Type' => 'application/json'
        }
        parse(conn.run_request(params[:method], "/#{API_VERSION}/#{path}", query, headers))
      end

      # Parses an OVH response. Faraday does not raise on an error status:
      # without this check, a refused message would read as a sent one.
      #
      # @param response [Faraday::Response] The OVH response
      # @return [Hash] The parsed JSON body
      # @raise [Error] When OVH answers with an error status
      def parse(response)
        body = JSON.parse(response.body)
        return body if response.success?

        raise Error.new(response.status, body['message'])
      end

      # Sends an SMS message via the OVH API.
      #
      # @param message [Hash] The SMS parameters
      # @option message [String] :message The SMS content
      # @option message [Array<String>] :receivers List of recipient phone numbers
      # @option message [String] :sender The sender phone number or name
      # @option message [Boolean] :noStopClause Whether to omit STOP clause
      # @return [Hash] The parsed JSON response from OVH
      def send_sms(message = {})
        query("sms/#{self.class.service_name}/jobs", method: :post, query: message)
      end

      # Generates the OVH API signature and retrieves the server timestamp.
      #
      # The signature is computed as SHA1 hash of concatenated values:
      # application_secret + consumer_key + method + url + body + timestamp
      #
      # @param params [Hash] Parameters for signature generation
      # @option params [String] :method The HTTP method (uppercase)
      # @option params [String] :url The request URL path
      # @option params [String] :query The JSON-encoded request body
      # @return [Array<String, String>] The signature and timestamp
      def signature_timestamp(params = {})
        timestamp = conn.get("/#{API_VERSION}/auth/time").body
        pre_hash_signature = [
          self.class.application_secret,
          self.class.consumer_key,
          params[:method],
          "#{API_URL}/#{API_VERSION}/#{params[:url]}",
          params[:query],
          timestamp
        ].join('+')
        post_hash_signature = "$1$#{Digest::SHA1.hexdigest(pre_hash_signature)}"

        [post_hash_signature, timestamp]
      end
    end
  end
end
