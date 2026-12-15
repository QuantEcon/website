# frozen_string_literal: true

# Tests for check-front-matter.rb. Run from anywhere with plain Ruby (CI's build
# job runs it):
#
#   ruby .github/scripts/test-check-front-matter.rb
#
# Each case writes a small site to a temporary directory, copies the check into
# it and runs it there, as CI runs it in the repository.
require "fileutils"
require "minitest/autorun"
require "open3"
require "rbconfig"
require "tmpdir"

REPO = File.expand_path("../..", __dir__)
CHECK_SCRIPT = ".github/scripts/check-front-matter.rb"

TEAM_LAYOUT = <<~HTML
  {% assign team-members = site.team-members | where: 'role', 'Committee Members' | sort: 'last_name' %}
  {% assign ras = site.team-members | where: "role", "Research Assistant" %}
  {% assign leads = site.team-members | where: 'role', 'Committee Members' | where: 'tag', 'Lead Developer' %}
  {% assign team-members = site.team-members | where_exp: 'member', 'member.translator' | sort: 'last_name' %}
HTML
README = <<~MARKDOWN
  # website

  ## News Post Tags

  | Tag | Colour | Hex |
  |---|---|---|
  | `news` | Blue | `#0072bc` |
  | `workshop` | Green | `#4a7c3c` |

  ## Brand Colours

  | Name | Variable | Hex |
  |---|---|---|
  | `notatag` | `$qe-blue` | `#1364AC` |
MARKDOWN
POST = "_posts/2026-01-02-a-post.md"

def front_matter(fields, body = "Text.\n")
  "---\n#{fields.map { |key, value| "#{key}: #{value}\n" }.join}---\n#{body}"
end

# A site that passes, with one file of every kind the check reads.
SITE = {
  "README.md" => README,
  "_layouts/team.html" => TEAM_LAYOUT,
  "_layouts/books.html" => "{% assign all_books = site.projects | where: 'type', 'book' | sort: 'order' %}\n",
  "pages/code.md" => front_matter({ "permalink" => "/code/" }, "{% assign libraries = site.projects | where: 'type', 'code' %}\n"),
  "_team-members/ada.md" => front_matter("name" => "Ada", "role" => '"Committee Members"'),
  "_team-members/ben.md" => front_matter("name" => "Ben", "role" => '"Research Assistant"', "translator" => '"French Editor"'),
  "_team-members/cyd.md" => front_matter("name" => "Cyd", "role" => '"Translator"', "translator" => '"Farsi Editor"'),
  "_lectures/intro.md" => front_matter("title" => "Intro", "order" => 1),
  "_projects/a-book.md" => front_matter("name" => "A Book", "type" => "book", "order" => 2.5),
  "_projects/a-library.md" => front_matter("name" => "A Library", "type" => "code"),
  POST => front_matter("layout" => "post", "title" => '"A post"', "author" => "QuantEcon",
                       "excerpt" => "About the post.", "tag" => "[news, workshop]"),
  "pages/about.html" => front_matter({ "title" => "About", "permalink" => "/about/" }, "<p>About</p>\n")
}.freeze

class CheckFrontMatterTest < Minitest::Test
  def setup
    @tmp = Dir.mktmpdir("front-matter-test")
  end

  def teardown
    FileUtils.rm_rf(@tmp)
  end

  # Runs the check in a copy of SITE with `changes` applied: a nil value removes the file.
  def check(changes = {}, args: [], env: {})
    root = File.join(@tmp, "site")
    FileUtils.rm_rf(root)
    SITE.merge(changes).each do |path, content|
      next if content.nil?

      full = File.join(root, path)
      FileUtils.mkdir_p(File.dirname(full))
      File.binwrite(full, content)
    end
    FileUtils.mkdir_p(File.join(root, File.dirname(CHECK_SCRIPT)))
    FileUtils.cp(File.join(REPO, CHECK_SCRIPT), File.join(root, CHECK_SCRIPT))
    out, status = Open3.capture2e(env, RbConfig.ruby, CHECK_SCRIPT, *args, chdir: root)
    [out.force_encoding(Encoding::UTF_8), status.success?]
  end

  def assert_passes(changes = {})
    out, ok = check(changes)
    assert ok, out
    refute_includes out, "::error::"
    out
  end

  # The check must fail with exactly one error, which names the file and the reason.
  def assert_fails(changes, path, reason)
    out, ok = check(changes)
    refute ok, "the check passed:\n#{out}"
    errors = out.lines.grep(/\A::error::/)
    assert_equal 1, errors.size, out
    assert errors.first.start_with?("::error::#{path}: "), out
    assert_includes errors.first, reason
    out
  end

  def test_the_repository_passes
    out, status = Open3.capture2e(RbConfig.ruby, CHECK_SCRIPT, chdir: REPO)
    assert status.success?, out
    assert_match(/^Front matter OK \(\d+ team members, \d+ lecture series, \d+ projects, \d+ posts, \d+ pages\)$/, out)
  end

  def test_a_valid_site_passes
    out = assert_passes
    assert_equal "Front matter OK (3 team members, 1 lecture series, 2 projects, 1 posts, 2 pages)\n", out
  end

  def test_an_argument_is_refused
    out, ok = check(args: ["--fix"])
    refute ok
    assert_includes out, "::error::Unknown argument --fix."
  end

  # Team members

  def test_a_role_that_is_no_section_fails
    out = assert_fails({ "_team-members/dee.md" => front_matter("name" => "Dee", "role" => '"Committee Member"') },
                       "_team-members/dee.md", 'role "Committee Member" is no section of _layouts/team.html')
    assert_includes out, 'Use one of "Committee Members", "Research Assistant", or "Translator" with a translator field'
  end

  def test_a_role_must_match_a_section_exactly
    assert_fails({ "_team-members/dee.md" => front_matter("name" => "Dee", "role" => '"committee members"') },
                 "_team-members/dee.md", "is no section")
  end

  def test_a_member_without_a_role_fails
    assert_fails({ "_team-members/dee.md" => front_matter("name" => "Dee") }, "_team-members/dee.md", "has no role")
  end

  def test_a_translator_role_needs_a_translator_field
    assert_fails({ "_team-members/cyd.md" => front_matter("name" => "Cyd", "role" => '"Translator"') },
                 "_team-members/cyd.md", 'has role "Translator" and no translator field')
  end

  def test_a_translator_field_does_not_excuse_an_unknown_role
    assert_fails({ "_team-members/dee.md" => front_matter("name" => "Dee", "role" => '"Editor"', "translator" => '"French Editor"') },
                 "_team-members/dee.md", 'role "Editor" is no section')
  end

  def test_the_sections_are_read_from_the_team_layout
    member = { "_team-members/dee.md" => front_matter("name" => "Dee", "role" => '"QuantEcon Ambassador"') }
    assert_fails(member, "_team-members/dee.md", "is no section")
    layout = TEAM_LAYOUT + "{% assign team-members = site.team-members | where: 'role', 'QuantEcon Ambassador' %}\n"
    assert_passes(member.merge("_layouts/team.html" => layout))
  end

  def test_a_team_layout_without_sections_fails
    out, ok = check({ "_layouts/team.html" => "<h1>Team</h1>\n" })
    refute ok
    assert_includes out, "::error::_layouts/team.html has no `site.team-members | where: 'role', '...'` filter"
  end

  # Lectures and projects

  def test_a_lecture_series_without_an_order_fails
    assert_fails({ "_lectures/intro.md" => front_matter("title" => "Intro") }, "_lectures/intro.md", "has no order")
  end

  def test_an_order_that_is_not_a_number_fails
    assert_fails({ "_lectures/intro.md" => front_matter("title" => "Intro", "order" => '"1"') },
                 "_lectures/intro.md", 'order must be a number, not "1"')
  end

  def test_a_book_without_an_order_fails
    assert_fails({ "_projects/a-book.md" => front_matter("name" => "A Book", "type" => "book") },
                 "_projects/a-book.md", "has no order: a book needs a numeric order")
  end

  def test_a_code_library_needs_no_order
    assert_passes("_projects/another.md" => front_matter("name" => "Another", "type" => "code"))
  end

  def test_a_project_type_that_no_page_shows_fails
    out = assert_fails({ "_projects/a-tool.md" => front_matter("name" => "A Tool", "type" => "tool") },
                       "_projects/a-tool.md", 'no layout or page lists projects of type "tool"')
    assert_includes out, 'Use one of "book", "code"'
  end

  def test_a_project_without_a_type_fails
    assert_fails({ "_projects/a-tool.md" => front_matter("name" => "A Tool") }, "_projects/a-tool.md", "has no type")
  end

  def test_the_project_types_are_read_from_layouts_and_pages
    tool = { "_projects/a-tool.md" => front_matter("name" => "A Tool", "type" => "tool") }
    assert_passes(tool.merge("_layouts/software.html" => "{%- assign tools = site.projects | where: 'type', 'tool' -%}\n"))
    # pages/code.md is what lists type code.
    assert_fails({ "pages/code.md" => front_matter("permalink" => "/code/") }, "_projects/a-library.md", 'type "code"')
  end

  # Posts

  def test_a_post_needs_layout_post
    fields = { "title" => "A", "author" => "QuantEcon", "excerpt" => "About.", "tag" => "[news]" }
    assert_fails({ POST => front_matter(fields) }, POST, "needs layout: post (it has none)")
    assert_fails({ POST => front_matter(fields.merge("layout" => "default")) }, POST, 'needs layout: post (it has "default")')
  end

  def test_a_post_needs_a_title_author_and_excerpt
    fields = { "layout" => "post", "title" => "A", "author" => "QuantEcon", "excerpt" => "About.", "tag" => "[news]" }
    %w[title author excerpt].each do |field|
      assert_fails({ POST => front_matter(fields.reject { |key, _| key == field }) }, POST, "missing #{field}")
    end
    out, ok = check({ POST => front_matter(fields.merge("author" => '""', "excerpt" => "")) })
    refute ok, out
    assert_equal ["::error::#{POST}: missing author\n", "::error::#{POST}: missing excerpt\n"], out.lines.grep(/\A::error::/)
  end

  def test_a_post_needs_a_tag_from_the_readme
    fields = { "layout" => "post", "title" => "A", "author" => "QuantEcon", "excerpt" => "About." }
    assert_fails({ POST => front_matter(fields) }, POST, "has no tag. Use one or more of news, workshop")
    assert_fails({ POST => front_matter(fields.merge("tag" => "[]")) }, POST, "has no tag")
    assert_fails({ POST => front_matter(fields.merge("tag" => "[news, Workshops]")) }, POST,
                 'tag "Workshops" isn\'t in README.md\'s "News Post Tags" (news, workshop)')
    # Only the "News Post Tags" table counts, not a later one.
    assert_fails({ POST => front_matter(fields.merge("tag" => "notatag")) }, POST, 'tag "notatag"')
    assert_passes(POST => front_matter(fields.merge("tag" => "workshop")))
  end

  def test_a_post_named_without_a_date_and_slug_fails
    post = SITE[POST]
    ["2026-01-02.md", "2026-01-02-.md", "a-post.md", "2026-13-02-a-post.md", "26-1-2-a-post.md", "2026-01-02-a-post.txt"].each do |name|
      assert_fails({ POST => nil, "_posts/#{name}" => post }, "_posts/#{name}", "must be named YYYY-MM-DD-slug.md")
    end
    assert_passes(POST => nil, "_posts/2026/2026-01-02-a-post.markdown" => post)
  end

  # Pages

  def test_a_page_without_a_permalink_fails
    assert_fails({ "pages/about.html" => front_matter({ "title" => "About" }, "<p>About</p>\n") },
                 "pages/about.html", "has no permalink, so it is published under /pages/")
  end

  # Front matter

  def test_files_in_subfolders_are_checked
    assert_fails({ "pages/guides/example.md" => front_matter("title" => "Example") }, "pages/guides/example.md", "has no permalink")
    assert_fails({ "_team-members/past/dee.md" => front_matter("name" => "Dee", "role" => '"Visitor"') },
                 "_team-members/past/dee.md", 'role "Visitor" is no section')
    assert_fails({ "_lectures/python/intro.md" => front_matter("title" => "Intro") }, "_lectures/python/intro.md", "has no order")
    assert_fails({ "_projects/books/b.md" => front_matter("name" => "B", "type" => "book") }, "_projects/books/b.md", "has no order")
  end

  def test_a_file_without_front_matter_fails
    assert_fails({ "pages/about.html" => "<p>About</p>\n" }, "pages/about.html", "has no front matter")
  end

  def test_front_matter_that_never_closes_fails
    # The excerpt runs into the closing line, as a no-break space for a newline does.
    post = "---\nlayout: post\ntitle: A\nexcerpt: About. tag: [news]---\n\nText.\n"
    assert_fails({ POST => post }, POST, "its front matter has no closing --- line")
  end

  def test_front_matter_that_is_not_yaml_fails
    assert_fails({ "_lectures/intro.md" => "---\ntitle: [Intro\norder: 1\n---\n" }, "_lectures/intro.md",
                 "its front matter isn't valid YAML")
  end

  def test_empty_front_matter_is_read_as_no_fields
    assert_fails({ "pages/about.html" => "---\n---\n<p>About</p>\n" }, "pages/about.html", "has no permalink")
  end

  def test_windows_line_endings_are_read
    assert_passes("pages/about.html" => "---\r\ntitle: About\r\npermalink: /about/\r\n---\r\n<p>About</p>\r\n")
  end

  def test_every_problem_is_reported
    out, ok = check({ "_lectures/intro.md" => front_matter("title" => "Intro"),
                      "pages/about.html" => front_matter("title" => "About"),
                      POST => front_matter("layout" => "post", "title" => "A") })
    refute ok
    assert_equal 5, out.lines.grep(/\A::error::/).size, out
    refute_includes out, "Front matter OK"
  end

  def test_a_file_name_cannot_inject_a_workflow_command
    name = "_lectures/a\n::error::b.md"
    out, ok = check({ name => front_matter("title" => "Intro") })
    refute ok
    assert_equal 1, out.lines.grep(/\A::/).size, out
    assert_includes out, "a%0A::error::b.md"
  end

  def test_names_and_text_outside_ascii_are_read_in_any_locale
    name = "_team-members/zo\u00eb.md"
    member = "---\nname: Zo\u00eb\nrole: \"R\u00f4le\"\n---\n"
    %w[C C.UTF-8].each do |locale|
      out, ok = check({ name => member }, env: { "LANG" => locale, "LC_ALL" => locale })
      refute ok, out
      assert_includes out, "::error::#{name}: role \"R\u00f4le\" is no section", locale
    end
  end

  # Known problems

  def test_a_known_problem_is_reported_and_not_failed
    known = "_team-members/natasha.md"
    out = assert_passes(known => front_matter("name" => "N", "role" => '"QuantEcon Early Career Researchers"'))
    assert_includes out, "Known problem, not failed: #{known}: "
    assert_includes out, "Front matter OK"
  end

  def test_a_known_file_still_fails_its_other_rules
    known = "_projects/jupyter-book.md"
    assert_passes(known => front_matter("name" => "Jupyter Book", "type" => "tool"))
    # A book without an order isn't what this file is excused for.
    assert_fails({ known => front_matter("name" => "Jupyter Book", "type" => "book") }, known, "has no order")
  end

  def test_a_known_post_without_an_author_still_needs_its_other_fields
    known = "_posts/2025-12-02-imf-workshop-2025.md"
    fields = { "layout" => "post", "title" => "A", "excerpt" => "About.", "tag" => "[news]" }
    assert_passes(known => front_matter(fields))
    assert_fails({ known => front_matter(fields.reject { |key, _| key == "excerpt" }) }, known, "missing excerpt")
  end

  def test_a_corrected_known_file_asks_for_its_line_to_be_deleted
    known = "_team-members/natasha.md"
    out = assert_passes(known => front_matter("name" => "N", "role" => '"Committee Members"'))
    assert_includes out, "#{known} no longer breaks the rule that KNOWN in this script excuses it from"
  end
end
