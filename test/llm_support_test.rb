# frozen_string_literal: true

require_relative 'test_helper'

class LlmSupportTest < Minitest::Test
  include SQA::BI

  def test_extract_json_passes_hash_through
    hash = { 'a' => 1 }
    assert_equal hash, LlmSupport.extract_json(hash)
  end

  def test_extract_json_parses_raw_json_string
    assert_equal({ '0' => 40, '1' => 60 }, LlmSupport.extract_json('{"0": 40, "1": 60}'))
  end

  def test_extract_json_finds_object_inside_prose_and_fences
    content = "Here you go:\n```json\n{\"x\": 0.5}\n```\nHope that helps!"
    assert_equal({ 'x' => 0.5 }, LlmSupport.extract_json(content))
  end

  def test_extract_json_raises_on_missing_object
    assert_raises(SQA::BI::Error) { LlmSupport.extract_json('no json here') }
  end

  def test_extract_json_raises_on_malformed_json
    assert_raises(SQA::BI::Error) { LlmSupport.extract_json('{"a": }') }
  end

  def test_rekey_to_outcomes_matches_on_string_form
    raw = { '-1' => 10, '0' => 20, '1' => 70 }
    result = LlmSupport.rekey_to_outcomes(raw, [-1, 0, 1])
    assert_equal({ -1 => 10.0, 0 => 20.0, 1 => 70.0 }, result)
  end

  def test_rekey_to_outcomes_defaults_missing_keys_to_zero
    result = LlmSupport.rekey_to_outcomes({ 'a' => 5 }, %i[a b])
    assert_equal({ a: 5.0, b: 0.0 }, result)
  end

  def test_normalize_distribution_sums_to_one
    result = LlmSupport.normalize_distribution({ a: 30, b: 60, c: 10 })
    assert_in_delta 1.0, result.values.sum, 1e-9
    assert_in_delta 0.6, result[:b], 1e-3
  end

  def test_normalize_distribution_never_yields_exact_zero
    result = LlmSupport.normalize_distribution({ a: 100, b: 0 })
    assert result[:b].positive?, 'zero weight must be floored (Cromwell\'s rule)'
  end

  def test_normalize_distribution_floors_negative_weights
    result = LlmSupport.normalize_distribution({ a: -5, b: 5 })
    assert result[:a].positive?
    assert result[:a] < result[:b]
  end

  def test_choose_local_model_prefers_qwen_then_gpt_oss
    ids = ['bible-expert-24b', 'openai/gpt-oss-20b', 'qwen/qwen3.6-35b-a3b']
    assert_equal 'qwen/qwen3.6-35b-a3b', LlmSupport.choose_local_model(ids)
    assert_equal 'openai/gpt-oss-20b',
                 LlmSupport.choose_local_model(['bible-expert-24b', 'openai/gpt-oss-20b'])
  end

  def test_choose_local_model_never_picks_embedding_or_ocr_models
    ids = ['text-embedding-nomic-embed-text-v1.5', 'unlimited-ocr', 'kimi-k2.7-code']
    assert_equal 'kimi-k2.7-code', LlmSupport.choose_local_model(ids)
    assert_nil LlmSupport.choose_local_model(['text-embedding-nomic-embed-text-v1.5'])
  end

  def test_env_model_returns_nil_for_blank
    without_env('SQA_BI_LLM_MODEL', 'BI_LLM_MODEL') do
      ENV['BI_LLM_MODEL'] = '  '
      assert_nil LlmSupport.env_model
      ENV['BI_LLM_MODEL'] = 'qwen/qwen3.6-35b-a3b'
      assert_equal 'qwen/qwen3.6-35b-a3b', LlmSupport.env_model
    end
  end

  def test_env_model_prefers_the_namespaced_name_over_the_legacy_one
    without_env('SQA_BI_LLM_MODEL', 'BI_LLM_MODEL') do
      ENV['BI_LLM_MODEL'] = 'legacy-model'
      assert_equal 'legacy-model', LlmSupport.env_model

      ENV['SQA_BI_LLM_MODEL'] = 'namespaced-model'
      assert_equal 'namespaced-model', LlmSupport.env_model
    end
  end

  def test_clamp_likelihood_bounds_extremes
    assert_equal 0.001, LlmSupport.clamp_likelihood(0.0)
    assert_equal 0.999, LlmSupport.clamp_likelihood(1.0)
    assert_in_delta 0.42, LlmSupport.clamp_likelihood(0.42), 1e-9
  end

  def test_local_api_base_maps_local_providers_and_nils_the_cloud
    assert_equal LlmSupport.lms_api_base,   LlmSupport.local_api_base(:lms)
    assert_equal LlmSupport.apfel_api_base, LlmSupport.local_api_base(:apfel)
    assert_nil LlmSupport.local_api_base(:cloud)
    assert_nil LlmSupport.local_api_base(:anything_else)
  end

  # Records every setter call; answers respond_to? only for listed writers.
  class RecordingConfig
    attr_reader :set

    def initialize(writers = [])
      @writers = writers
      @set = {}
    end

    def respond_to_missing?(name, include_private = false)
      @writers.include?(name) || super
    end

    def public_send(name, value)
      @set[name] = value
    end
  end

  def test_local_api_bases_lists_both_local_providers
    assert_equal({ lms: LlmSupport.lms_api_base, apfel: LlmSupport.apfel_api_base },
                 LlmSupport.local_api_bases)
  end

  def test_apply_cloud_keys_sets_only_the_keys_present
    config = RecordingConfig.new
    LlmSupport.apply_cloud_keys(config, env: { 'ANTHROPIC_API_KEY' => 'a-key', 'GEMINI_API_KEY' => 'g-key' })
    assert_equal({ :anthropic_api_key= => 'a-key', :gemini_api_key= => 'g-key' }, config.set)
  end

  def test_apply_local_bases_skips_providers_the_config_does_not_know
    config = RecordingConfig.new([:lms_api_base=])
    LlmSupport.apply_local_bases(config, bases: { lms: 'http://l/v1', apfel: 'http://a/v1' })
    assert_equal({ :lms_api_base= => 'http://l/v1' }, config.set)
  end

  def test_resolution_label_names_the_server_for_a_local_provider
    assert_equal 'lms — qwen/qwen3.8-27b at http://localhost:1234/v1',
                 LlmSupport.resolution_label(:lms, 'qwen/qwen3.8-27b', 'http://localhost:1234/v1')
  end

  def test_resolution_label_omits_the_server_for_the_cloud
    assert_equal 'cloud — claude-haiku-4-5',
                 LlmSupport.resolution_label(:cloud, 'claude-haiku-4-5', nil)
  end

  def test_resolution_label_flags_a_local_server_with_no_chat_model
    # A server that only offers embedding models resolves to no model at
    # all; say so rather than printing a bare provider name.
    assert_equal 'lms — (no chat model available) at http://localhost:1234/v1',
                 LlmSupport.resolution_label(:lms, nil, 'http://localhost:1234/v1')
  end

  def test_current_resolution_with_an_explicit_cloud_provider_makes_no_network_call
    assert_equal 'cloud — my-model',
                 LlmSupport.current_resolution('my-model', provider: :cloud)
  end

  def test_current_resolution_falls_back_to_the_default_cloud_model
    # env_model would otherwise leak a developer's own SQA_BI_LLM_MODEL
    # into this assertion.
    without_env('SQA_BI_LLM_MODEL', 'BI_LLM_MODEL') do
      assert_equal "cloud — #{LlmSupport::CLOUD_DEFAULT_MODEL}",
                   LlmSupport.current_resolution(provider: :cloud)
    end
  end

  private

  # Run the block with the named environment variables unset, restoring
  # whatever was there afterwards.
  def without_env(*names)
    saved = names.to_h { |name| [name, ENV.fetch(name, nil)] }
    names.each { |name| ENV.delete(name) }
    yield
  ensure
    saved.each { |name, value| value.nil? ? ENV.delete(name) : ENV[name] = value }
  end
end
