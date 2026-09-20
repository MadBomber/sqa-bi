# frozen_string_literal: true

# Resolves which Gemfile a demo run should activate.
#
# The workspace's direnv exports BUNDLE_GEMFILE as a bare relative name
# ("Gemfile" or "Gemfile.local", per `asgard dev` / `asgard prod`) so that
# each repo in the workspace picks up its own. Bundler resolves that name
# against the current directory — which, for a demo launched by its
# shebang, is this examples/ directory, not the repo root. The lookup then
# fails, Bundler is never activated, and RubyGems resolves against the
# whole rbenv gemset instead: json 3.x wins, and ruby_llm 2.0 (`json < 3`)
# dies with an opaque Gem::ConflictError.
#
# Requiring this file has no side effects; common.rb applies the result.
module ExampleBundle
  module_function

  # Absolute path of the Gemfile a demo run should activate.
  #
  # @param repo_root [String] absolute path to the sqa-bi checkout
  # @param env_value [String, nil] raw BUNDLE_GEMFILE from the environment
  # @return [String] absolute path; falls back to <repo_root>/Gemfile when
  #   env_value is blank or names a file the repo does not have
  def gemfile_path(repo_root, env_value)
    name = env_value.to_s.strip
    return File.join(repo_root, 'Gemfile') if name.empty?

    path = File.absolute_path?(name) ? name : File.join(repo_root, name)
    File.exist?(path) ? path : File.join(repo_root, 'Gemfile')
  end
end
