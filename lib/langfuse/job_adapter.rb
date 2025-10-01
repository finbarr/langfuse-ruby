# frozen_string_literal: true

module Langfuse
  # Adapter to handle different job processing backends
  class JobAdapter
    attr_reader :backend

    def initialize(backend = nil)
      @backend = backend || Langfuse.configuration.job_backend || :synchronous
    end

    def enqueue(event_hashes)
      case @backend
      when :sidekiq
        enqueue_sidekiq(event_hashes)
      when :active_job
        enqueue_active_job(event_hashes)
      when :synchronous
        enqueue_synchronous(event_hashes)
      else
        raise ArgumentError, "Unknown job backend: #{@backend}"
      end
    end

    private

    def enqueue_sidekiq(event_hashes)
      unless defined?(Langfuse::BatchWorker)
        raise "Sidekiq support not loaded. Add: require 'langfuse-ruby/sidekiq' to your code"
      end

      # Sidekiq 8+ requires all job arguments to be JSON-native types (strings, not symbols)
      stringified_events = event_hashes.map { |event| stringify_keys(event) }
      Langfuse::BatchWorker.perform_async(stringified_events)
    end

    def enqueue_active_job(event_hashes)
      unless defined?(Langfuse::Jobs::BatchIngestionJob)
        raise "ActiveJob support not loaded. Add: require 'langfuse-ruby/active_job' to your code"
      end

      Langfuse::Jobs::BatchIngestionJob.perform_later(event_hashes)
    end

    def enqueue_synchronous(event_hashes)
      # Direct synchronous processing
      ApiClient.new(Langfuse.configuration).ingest(event_hashes)
    end

    # Recursively converts all hash keys to strings for JSON serialization
    def stringify_keys(value)
      case value
      when Hash
        value.transform_keys(&:to_s).transform_values { |v| stringify_keys(v) }
      when Array
        value.map { |v| stringify_keys(v) }
      else
        value
      end
    end
  end
end
