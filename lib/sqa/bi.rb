# frozen_string_literal: true

require_relative "bi/version"
require_relative "bi/measures"
require_relative "bi/prior"
require_relative "bi/likelihood"
require_relative "bi/posterior"
require_relative "bi/time_series_predictor"
require_relative "bi/llm_support"
require_relative "bi/llm_prior_elicitor"
require_relative "bi/llm_likelihood_estimator"

module SQA
  # Bayesian inference over discrete outcomes from time series data.
  #
  # SQA::BI answers questions of the form "given these features, what is
  # the probability distribution over outcomes?" — where the outcomes are
  # a small ordered set such as [-2, -1, 0, 1, 2] (strong downtrend
  # through strong uptrend). It provides:
  #
  # - Prior distributions with Laplace smoothing
  # - Gaussian kernel density estimation for likelihoods
  # - Bayesian posterior computation, with entropy, confidence,
  #   KL divergence from the prior, and sampling
  # - An LLM as an optional prior elicitor or likelihood function over
  #   textual evidence, where Ruby still does all the arithmetic
  #
  # The core math is domain-agnostic — it knows nothing about markets.
  # This gem therefore does not depend on the +sqa+ gem; see
  # +examples/03_stock_market_prediction_v2.rb+ for the market-facing
  # side, which bridges SQA::DataFrame into a feature vector.
  #
  # @example Basic usage
  #   include SQA::BI
  #
  #   predictor = TimeSeriesPredictor.new(
  #     outcomes: [-2, -1, 0, 1, 2],
  #     bandwidth: 1.0
  #   )
  #
  #   predictor.train([1.0, 2.0, 3.0], outcome: 1)
  #   predictor.train([1.1, 2.1, 2.9], outcome: 1)
  #
  #   posterior = predictor.predict([1.05, 2.05, 3.0])
  #   puts posterior.summary
  module BI
    class Error < StandardError; end

    # Convenience constructor for a predictor.
    #
    # @param outcomes [Array] discrete outcomes
    # @param bandwidth [Float] kernel bandwidth
    # @return [TimeSeriesPredictor]
    def self.predictor(outcomes:, bandwidth: 1.0, **)
      TimeSeriesPredictor.new(outcomes: outcomes, bandwidth: bandwidth, **)
    end
  end
end
