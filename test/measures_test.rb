# frozen_string_literal: true

require_relative 'test_helper'

class MeasuresTest < Minitest::Test
  include SQA::BI

  def test_entropy_of_a_uniform_distribution_is_log2_of_its_size
    assert_in_delta 2.0, Measures.entropy([0.25] * 4), 1e-12
  end

  def test_entropy_ignores_zero_probabilities
    assert_in_delta 0.0, Measures.entropy([1.0, 0.0]), 1e-12
  end

  def test_entropy_term_is_zero_for_non_positive_probability
    assert_in_delta 0.0, Measures.entropy_term(0.0)
    assert_in_delta(-0.5, Measures.entropy_term(0.5), 1e-12)
  end

  def test_kl_divergence_of_identical_distributions_is_zero
    assert_in_delta 0.0, Measures.kl_divergence([[0.5, 0.5], [0.5, 0.5]]), 1e-12
  end

  def test_kl_divergence_sums_the_terms
    assert_in_delta 1.0, Measures.kl_divergence([[1.0, 0.5], [0.0, 0.5]]), 1e-12
  end

  def test_kl_term_skips_pairs_with_a_non_positive_side
    assert_in_delta 0.0, Measures.kl_term(0.0, 0.5)
    assert_in_delta 0.0, Measures.kl_term(0.5, 0.0)
  end

  def test_euclidean_distance
    assert_in_delta 5.0, Measures.euclidean_distance([0, 0], [3, 4]), 1e-12
  end

  def test_euclidean_distance_rejects_mismatched_dimensions
    assert_raises(ArgumentError) { Measures.euclidean_distance([1], [1, 2]) }
  end
end
