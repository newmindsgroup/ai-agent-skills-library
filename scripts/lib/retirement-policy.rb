# Version-Timestamp: 2026-12-08 09:37:08 AST
require 'json'

# Apply exact source variants, never a name-only ban across publishers.
module RetirementPolicy
  TOOLS = %w[* claude-code cursor codex windsurf opencode antigravity].freeze

  def self.load(path, entries)
    rules = JSON.parse(File.read(path)).fetch('skills')
    raise 'Empty retirement policy' unless rules.is_a?(Array) && !rules.empty?
    seen = []
    rules.each do |rule|
      key = [rule.fetch('source_slug'), rule.fetch('name')]
      raise "Duplicate retirement rule: #{key}" if seen.include?(key)
      seen << key
      historical = rule['historical_absent'] == true
      fields = historical ? %w[name] : %w[name source_slug]
      fields.each do |field|
        raise "Invalid retirement #{field}" unless rule[field].match?(/\A[a-z0-9][a-z0-9-]*\z/)
      end
      tools = rule.fetch('tools')
      raise 'Invalid retirement tools' unless tools.is_a?(Array) && !tools.empty? && (tools - TOOLS).empty?
      %w[status reason].each do |field|
        value = rule.fetch(field)
        raise "Invalid retirement #{field}" unless value.is_a?(String) && !value.strip.empty? && !value.match?(/[\t\r\n]/)
      end
      if historical
        raise 'Invalid historical retirement scope' unless rule['source_slug'] == '*' && tools == ['claude-code']
        raise 'Historical skill reintroduced; review retirement policy' if entries.any? { |entry| entry['name'] == rule['name'] }
      else
        matches = entries.select { |entry| matches?(rule, entry) }
        raise "Retirement source must resolve once: #{key}" unless matches.length == 1
      end
    end
    rules
  end

  def self.matches?(rule, entry)
    entry['canonical_path'] == "sources/#{rule['source_slug']}/skills/#{rule['name']}/"
  end

  def self.blocked?(rules, entry, tool)
    rules.any? { |rule| matches?(rule, entry) && (rule['tools'].include?('*') || rule['tools'].include?(tool)) }
  end
end
