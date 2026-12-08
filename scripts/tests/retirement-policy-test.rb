#!/usr/bin/env ruby
# Version-Timestamp: 2026-12-08 09:37:08 AST
require 'minitest/autorun'
require 'tmpdir'
require 'open3'
require_relative '../lib/retirement-policy'

class RetirementPolicyTest < Minitest::Test
  ROOT = File.expand_path('../..', __dir__)

  def test_source_and_destination_scopes
    rules = [{'name'=>'architecture', 'source_slug'=>'community', 'tools'=>['claude-code']}]
    original = {'canonical_path'=>'sources/community/skills/architecture/'}
    other = {'canonical_path'=>'sources/maintained/skills/architecture/'}
    assert RetirementPolicy.blocked?(rules, original, 'claude-code')
    refute RetirementPolicy.blocked?(rules, original, 'codex')
    refute RetirementPolicy.blocked?(rules, other, 'claude-code')
  end

  def test_policy_rejects_unresolved_source
    path = File.join(ROOT, 'manifests/skill-retirement-policy.json')
    assert_raises(RuntimeError) { RetirementPolicy.load(path, []) }
  end

  def test_generated_export_excludes_retired_variants_without_destroying_sources
    %w[graphify frontend-design ai-product lint-and-validate].each do |name|
      assert File.file?(File.join(ROOT, 'sources/sickn33-antigravity-awesome-skills/skills', name, 'SKILL.md'))
      refute File.exist?(File.join(ROOT, 'dist/skills', name)), "Retired export remains: #{name}"
      Dir.glob(File.join(ROOT, 'dist/bundles/*.txt')).each do |bundle|
        refute_includes File.readlines(bundle, chomp: true), name
      end
    end
  end

  def test_legacy_graphify_installer_fails_without_creating_a_skill
    Dir.mktmpdir do |home|
      output, status = Open3.capture2e({'HOME'=>home}, 'bash', File.join(ROOT, 'installers/superpowers-stack/scripts/09-install-graphify.sh'))
      refute status.success?
      assert_includes output, 'retired'
      refute File.exist?(File.join(home, '.claude/skills/graphify'))
    end
  end
end
