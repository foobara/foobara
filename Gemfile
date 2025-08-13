require_relative "version"

source "https://rubygems.org"
ruby Foobara::Version::MINIMUM_RUBY_VERSION
gemspec

# gem "foobara-util", path: "../util"
# gem "inheritable-thread-vars", path: "../inheritable-thread-vars"
# gem "foobara-lru-cache", path: "../lru-cache"

group :development do
  gem "guard-rspec"
end

group :development, :ci do
  gem "foobara-rubocop-rules", ">= 1.0.0" # , path: "../rubocop-rules"
  gem "rake"
  gem "rubocop"
  gem "rubocop-rake"
  gem "rubocop-rspec"
end

group :development, :test, :ci do
  gem "rspec"
<<<<<<< HEAD
=======

  platforms :mri do
    gem "byebug"
    gem "pry-byebug"
    gem "ruby-prof"
  end
>>>>>>> 6043ab58 (Get test suite and Rubocop green with jruby to try it out)
end

group :development, :test do
  gem "ruby-prof"

  gem "debug"

  gem "pry"
  gem "pry-byebug"
end

group :test, :ci do
  gem "foobara-crud-driver-spec-helpers", "< 2.0.0" # , path: "../crud-driver-spec-helpers"
  gem "foobara-spec-helpers", "< 2.0.0" # , path: "../spec-helpers"
  gem "rspec-its"
  gem "simplecov"
end
