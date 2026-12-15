# Check the front matter of the site's content for mistakes that Jekyll accepts
# in silence: the build passes, and the file is missing from a page or published
# at the wrong address. AGENTS.md ("Content") describes each of them.
#
#   _team-members/  role must be a section of _layouts/team.html, or "Translator"
#                   with a translator field: any other member is in no section.
#   _lectures/      order must be a number: without one the series sorts last.
#   _projects/      type must be one a layout or page lists, and a book needs a
#                   numeric order.
#   _posts/         the name must be YYYY-MM-DD-slug.md (Jekyll skips any other),
#                   with layout: post, a title, author and excerpt, and tags from
#                   README.md's "News Post Tags".
#   pages/          permalink must be set, or the page is published under /pages/.
#
# The sections, the project types and the tags are read from the layouts, pages
# and README.md, so the check follows them when they change.
#
#   ruby .github/scripts/check-front-matter.rb
require "date"
require "yaml"

# File names and front matter are UTF-8, whatever the locale says.
Encoding.default_external = Encoding::UTF_8
$stdout.set_encoding(Encoding::UTF_8)

ROOT = File.expand_path("../..", __dir__)
USAGE = "Usage: ruby .github/scripts/check-front-matter.rb".freeze
# Jekyll reads these folders at every depth, so the check does too.
CONTENT = "**/*.{md,markdown,html}".freeze
# The role of a translator who is in no other section (AGENTS.md, "Content").
TRANSLATOR_ROLE = "Translator".freeze
# Where a Liquid template can list projects by type.
PROJECT_LISTS = ["_layouts/**/*.html", "_includes/**/*.html", "pages/#{CONTENT}", "index.{md,html}"].freeze
# Jekyll's own pattern (Jekyll::Document::DATE_FILENAME_MATCHER) with a slug required.
POST_NAME = /\A(\d{4})-(\d{2})-(\d{2})-[^.].*\.(md|markdown|html)\z/
POST_FIELDS = %w[title author excerpt].freeze

# Files on main that break a rule, and why each is reported and not failed: what
# the file should say is its owner's decision, which this check can't make. Each
# is printed on every run. Correct the file and delete its line here, and don't
# add a line for new content.
#   path => [the field the rule is about, what is wrong]
KNOWN = {
  "_team-members/natasha.md" =>
    ["role", "its role, \"QuantEcon Early Career Researchers\", is no section of _layouts/team.html, so /team/ doesn't show this member"],
  "_projects/jupyter-book.md" => ["type", "no layout or page lists projects of type \"tool\", so no page shows it"],
  "_projects/workshops.md" => ["type", "no layout or page lists projects of type \"resource\", so no page shows it"],
  "_posts/2019-04-11-run-quantecon-lectures-with-google-colab.md" =>
    ["front matter", "its front matter never closes (line 5 runs the excerpt, the tag and the closing --- together, joined by " \
                     "no-break spaces), so Jekyll shows those lines as the post's first paragraph and applies none of them"],
  "_posts/2025-10-07-bank-of-portugal-workshop.md" => ["author", "it has no author"],
  "_posts/2025-12-02-imf-workshop-2025.md" => ["author", "it has no author"],
  "pages/2024-11-20-rba-workshop.md" =>
    ["permalink", "it has a news post's front matter and no permalink, so it is published at /pages/2024-11-20-rba-workshop.html"]
}.freeze

def blank?(value)
  value.nil? || value.to_s.strip.empty?
end

# A workflow command ends at a newline, and file names and YAML values can hold
# one, so escape it (with % and CR) the way GitHub's toolkit does.
def annotation(message)
  message.gsub("%", "%25").gsub("\r", "%0D").gsub("\n", "%0A")
end

def site_files(*patterns)
  patterns.flat_map { |pattern| Dir.glob(pattern, base: ROOT) }.sort.uniq
          .select { |path| File.file?(File.join(ROOT, path)) }
end

def read(path)
  File.read(File.join(ROOT, path), encoding: "UTF-8")
end

# The front matter as a Hash, or a String saying why it can't be read. Jekyll
# treats a file as content only when it starts with a line of three dashes.
def front_matter(path)
  text = read(path)
  return "has no front matter: it must start with a --- line" unless text.valid_encoding? && text =~ /\A---[ \t]*\r?\n/

  match = text.match(/\A---[ \t]*\r?\n(.*?\r?\n)?(---|\.\.\.)[ \t]*(\r?\n|\z)/m)
  return "its front matter has no closing --- line" unless match

  data = YAML.safe_load(match[1].to_s, permitted_classes: [Date, Time], aliases: true)
  return {} if data.nil?

  data.is_a?(Hash) ? data : "its front matter must be a mapping of fields"
rescue Psych::Exception => e
  "its front matter isn't valid YAML (#{e.message})"
end

# The strings of every `where: '<key>', '<value>'` filter after `source` in a
# template: the values a file's field has to equal to be listed there.
def listed_values(text, source, key)
  quoted = "(?:'([^']*)'|\"([^\"]*)\")"
  text.scan(/#{Regexp.escape(source)}\s*\|\s*where:\s*["']#{Regexp.escape(key)}["']\s*,\s*#{quoted}/)
      .map { |single, double| single || double }
end

def quote_list(values)
  values.map { |value| "\"#{value}\"" }.join(", ")
end

if ARGV.any?
  puts "::error::#{annotation("Unknown argument #{ARGV.first}. #{USAGE}")}"
  exit 1
end

errors = []  # [path, field, message]
problems = [] # what stops a rule from being checked at all

# What the rules compare with, read from the site itself.
team_layout = "_layouts/team.html"
sections = []
if File.file?(File.join(ROOT, team_layout))
  sections = listed_values(read(team_layout), "site.team-members", "role").uniq
  if sections.empty?
    problems << "#{team_layout} has no `site.team-members | where: 'role', '...'` filter, so the sections of /team/ can't be read. " \
                "Update listed_values in this script to match the layout."
  end
elsif !site_files("_team-members/#{CONTENT}").empty?
  problems << "#{team_layout} is missing, so the sections of /team/ can't be read."
end

shown_types = site_files(*PROJECT_LISTS).flat_map { |path| listed_values(read(path), "site.projects", "type") }.uniq.sort
if shown_types.empty? && !site_files("_projects/#{CONTENT}").empty?
  problems << "No layout or page has a `site.projects | where: 'type', '...'` filter, so the project types that pages show can't be read. " \
              "Update listed_values in this script to match the layouts."
end

tags = []
if File.file?(File.join(ROOT, "README.md"))
  section = read("README.md")[/^## News Post Tags\s*$(.*?)(?=^## |\z)/m, 1].to_s
  tags = section.scan(/^\|\s*`([^`]+)`\s*\|/).flatten
end
if tags.empty? && !site_files("_posts/**/*").empty?
  problems << "README.md has no \"News Post Tags\" table with a tag in backticks in each row's first cell, so the tags of posts can't be checked."
end

checked = Hash.new(0)
# Yields each content file under `dir` with its front matter. A file whose front
# matter can't be read is reported here and skipped.
each_file = lambda do |kind, pattern, &rule|
  site_files(pattern).each do |path|
    checked[kind] += 1
    data = front_matter(path)
    if data.is_a?(String)
      errors << [path, "front matter", data]
    else
      rule.call(path, data)
    end
  end
end

each_file.call("team members", "_team-members/#{CONTENT}") do |path, data|
  role = data["role"]
  next if sections.empty?

  if blank?(role)
    errors << [path, "role", "has no role, so /team/ doesn't show this member. Use one of #{quote_list(sections)}, " \
                             "or \"#{TRANSLATOR_ROLE}\" with a translator field"]
  elsif role == TRANSLATOR_ROLE
    if blank?(data["translator"])
      errors << [path, "role", "has role \"#{TRANSLATOR_ROLE}\" and no translator field (such as \"French Editor\"), so /team/ doesn't show this member"]
    end
  elsif !sections.include?(role)
    errors << [path, "role", "role #{role.inspect} is no section of #{team_layout}, so /team/ doesn't show this member. " \
                             "Use one of #{quote_list(sections)}, or \"#{TRANSLATOR_ROLE}\" with a translator field"]
  end
end

needs_order = lambda do |path, data, what|
  next if data["order"].is_a?(Numeric)

  problem = data.key?("order") ? "order must be a number, not #{data['order'].inspect}" : "has no order"
  errors << [path, "order", "#{problem}: #{what} needs a numeric order, or it sorts last"]
end

each_file.call("lecture series", "_lectures/#{CONTENT}") do |path, data|
  needs_order.call(path, data, "a lecture series")
end

each_file.call("projects", "_projects/#{CONTENT}") do |path, data|
  type = data["type"]
  if blank?(type)
    errors << [path, "type", "has no type, so no page shows it. Use one of #{quote_list(shown_types)}"] unless shown_types.empty?
  elsif !shown_types.empty? && !shown_types.include?(type)
    errors << [path, "type", "no layout or page lists projects of type #{type.inspect}, so no page shows it. Use one of #{quote_list(shown_types)}"]
  end
  needs_order.call(path, data, "a book") if type == "book"
end

site_files("_posts/**/*").each do |path|
  name = File.basename(path)
  next if name.start_with?(".")

  checked["posts"] += 1
  match = name.match(POST_NAME)
  unless match && Date.valid_date?(*match.captures.first(3).map(&:to_i))
    errors << [path, "file name", "must be named YYYY-MM-DD-slug.md, with a real date and a slug: Jekyll skips a post named any other way"]
    next
  end
  data = front_matter(path)
  if data.is_a?(String)
    errors << [path, "front matter", data]
    next
  end
  unless data["layout"] == "post"
    errors << [path, "layout", "needs layout: post (it has #{data.key?('layout') ? data['layout'].inspect : 'none'}), or it renders without the post's heading and date"]
  end
  missing = POST_FIELDS.select { |field| blank?(data[field]) }
  # One error for each field, so that KNOWN excuses a file for one of them only.
  missing.each { |field| errors << [path, field, "missing #{field}"] }
  post_tags = data["tag"].is_a?(Array) ? data["tag"] : [data["tag"]]
  if blank?(data["tag"]) || post_tags.empty?
    errors << [path, "tag", "has no tag. Use one or more of #{tags.join(', ')} (README.md, \"News Post Tags\")"] unless tags.empty?
  else
    unknown = post_tags.reject { |tag| tags.include?(tag) }
    unless unknown.empty? || tags.empty?
      errors << [path, "tag", "tag #{unknown.map(&:inspect).join(', ')} isn't in README.md's \"News Post Tags\" (#{tags.join(', ')}), so its badge has no colour"]
    end
  end
end

each_file.call("pages", "pages/#{CONTENT}") do |path, data|
  next unless blank?(data["permalink"])

  errors << [path, "permalink", "has no permalink, so it is published under /pages/ and not at an address of its own"]
end

# A known file is reported, not failed, for the one field its line names.
failures = []
known = []
errors.each do |path, field, message|
  if KNOWN.key?(path) && KNOWN[path].first == field
    known << path
  else
    failures << "#{path}: #{message}"
  end
end
KNOWN.each do |path, (_field, why)|
  if known.include?(path)
    puts "Known problem, not failed: #{path}: #{why}. Correct it, then delete its line from KNOWN in this script."
  elsif File.file?(File.join(ROOT, path))
    puts "#{path} no longer breaks the rule that KNOWN in this script excuses it from: delete its line there."
  end
end

failures = problems + failures
if failures.empty?
  counts = checked.map { |kind, count| "#{count} #{kind}" }
  puts "Front matter OK (#{counts.empty? ? 'no content files' : counts.join(', ')})"
else
  failures.each { |failure| puts "::error::#{annotation(failure)}" }
  exit 1
end
