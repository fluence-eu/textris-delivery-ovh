# frozen_string_literal: true

require 'test_helper'

class OvhTest < Minitest::Test
  def setup
    @stubs = Faraday::Adapter::Test::Stubs.new
    @stubs.get('/1.0/auth/time') { [200, {}, '1765190000'] }
    @stubs.post('/1.0/sms/sms-test/jobs') do
      [200, {}, { ids: [264_771_438], validReceivers: ['+33612345678'] }.to_json]
    end
    Textris::Delivery::Ovh.service_name = 'sms-test'
    @message = Textris::Message.new(content: 'Code 123456', from: 'Fluence', to: '+33612345678')
  end

  def test_deliver_reports_the_job_ids_with_the_message
    events = []
    callback = ->(*, payload) { events << payload }

    ActiveSupport::Notifications.subscribed(callback, 'deliver.textris_ovh') { delivery.deliver('+33612345678') }

    assert_equal 1, events.size
    assert_same @message, events.first[:message]
    assert_equal [264_771_438], events.first[:ids]
  end

  private

  def delivery
    stubs = @stubs
    Textris::Delivery::Ovh.new(@message).tap do |ovh|
      ovh.define_singleton_method(:conn) { Faraday.new(url: Textris::Delivery::Ovh::API_URL) { |f| f.adapter(:test, stubs) } }
    end
  end
end
