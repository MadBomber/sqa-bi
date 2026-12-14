# frozen_string_literal: true

module SQA
  module BI
    # Stateless numeric measures shared by Prior, Posterior and Likelihood.
    #
    # Every method is a module_function over plain Ruby values, so each
    # can be tested in isolation without building a distribution.
    module Measures
      module_function

      # Shannon entropy of a probability distribution.
      #
      # @param probabilities [Enumerable<Float>] probability values
      # @return [Float] entropy in bits
      def entropy(probabilities)
        -probabilities.sum(0.0) { |prob| entropy_term(prob) }
      end

      # One outcome's contribution to entropy (before negation).
      # Zero-probability outcomes contribute nothing (0 log 0 = 0).
      #
      # @param prob [Float]
      # @return [Float] prob * log2(prob), or 0.0 when prob is not positive
      def entropy_term(prob)
        prob.positive? ? prob * Math.log2(prob) : 0.0
      end

      # Kullback-Leibler divergence D(p || q).
      #
      # @param pairs [Enumerable<Array(Float, Float)>] [p, q] probability pairs
      # @return [Float] divergence in bits
      def kl_divergence(pairs)
        pairs.sum(0.0) { |p, q| kl_term(p, q) }
      end

      # One outcome's contribution to KL divergence. Outcomes where either
      # probability is not positive contribute nothing.
      #
      # @param p [Float] probability under the updated distribution
      # @param q [Float] probability under the reference distribution
      # @return [Float]
      def kl_term(p, q)
        return 0.0 unless p.positive? && q.positive?

        p * Math.log2(p / q)
      end

      # Euclidean distance between two equal-length numeric vectors.
      #
      # @param left [Array<Numeric>]
      # @param right [Array<Numeric>]
      # @return [Float]
      # @raise [ArgumentError] when the vectors differ in dimension
      def euclidean_distance(left, right)
        raise ArgumentError, 'Feature vectors must have same dimension' unless left.size == right.size

        Math.sqrt(left.zip(right).sum(0.0) { |l, r| (l - r)**2 })
      end
    end
  end
end
