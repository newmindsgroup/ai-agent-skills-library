# Version-Timestamp: 2026-12-30 16:42:35 AST
require 'digest'
require 'find'

module Distribution
  def self.files(folder)
    result = {}
    Find.find(folder) do |path|
      abort "Linked source: #{path}" if File.symlink?(path)
      next if File.directory?(path)
      rel = path.delete_prefix(folder + '/')
      unless File.file?(path) && !File.executable?(path) && rel.match?(%r{\A(?:[a-zA-Z0-9_./-]+\.md|LICENSE[.a-zA-Z0-9_-]*)\z})
        abort "Unexpected package file: #{rel}"
      end
      result[rel] = Digest::SHA256.hexdigest(File.binread(path).gsub("\r\n", "\n"))
    end
    result
  end

  def self.select(entries, policy, retirements, quarantine)
    selected = policy.fetch('skills').map do |name, rule|
      abort "Invalid skill ID" unless name.match?(/\A[a-z0-9]+(?:-[a-z0-9]+)*\z/)
      item = entries.find { |e| e['canonical_path'] == "sources/original/skills/#{name}/" }
      abort "Unresolved published skill: #{name}" unless item && item['frontmatter_name'] == name
      if quarantine.any? { |q| q['name'] == name } || retirements.any? { |r| RetirementPolicy.matches?(r, item) }
        abort "Restricted skill: #{name}"
      end
      abort "Review changed files for #{name}" unless files(item['filesystem_path']) == rule.fetch('files')
      abort "Invalid metadata: #{name}" unless item['description'].size.between?(1, 1024) && item['license'] != 'Unspecified' && !rule.fetch('tags').empty?
      item.merge!(rule.slice('category', 'tags', 'provenance'))
      origin = item.fetch('provenance')
      if origin.start_with?('curation/')
        abort "Missing provenance for #{name}" unless File.file?(origin)
        item['trust']['review_status'] = 'licensed-adaptation'
      end
      item['trust']['trust_summary'] = origin
      item
    end
    abort 'Empty distribution' if selected.empty?
    bodies = selected.map { |item| File.read(File.join(item['filesystem_path'], 'SKILL.md')).split(/^---\s*$/, 3).last.to_s.strip }
    abort 'Duplicate or empty published instructions' if bodies.uniq.size != selected.size || bodies.include?('')
    selected
  end

  def self.inventory(entries, selected, retirements)
    published = selected.map { |e| e['name'] }
    fingerprints = entries.map do |e|
      body = File.read(File.join(e['filesystem_path'], 'SKILL.md')).split(/^---\s*$/, 3).last.to_s.strip
      [e['canonical_path'], Digest::SHA256.hexdigest(body)]
    end.to_h
    counts = fingerprints.values.group_by(&:itself)
    rows = ["path\tname\tsource\tdisposition\tduplicate_group\tflags"]
    (entries - selected).each do |e|
      path = e['canonical_path'].chomp('/')
      hash = fingerprints.fetch(e['canonical_path'])
      duplicate = counts.fetch(hash).length > 1 ? hash[0, 12] : ''
      flags = e['risk_flags'].dup
      flags << 'contains-code' if Dir.glob(File.join(e['filesystem_path'], '**', '*')).any? { |f| f.match?(/\.(py|sh|ps1|rb|js|ts|mjs|bat|exe|go)$/i) }
      status = if retirements.any? { |r| RetirementPolicy.matches?(r, e) }
                 'retirement-policy'
               elsif published.include?(e['name']) || path.start_with?('sources/original/')
                 'superseded'
               elsif !duplicate.empty?
                 'duplicate-body'
               elsif e['source']['type'] == 'runtime'
                 'runtime-managed'
               elsif !flags.empty?
                 'needs-review'
               else
                 'reference-only'
               end
      rows << [path, e['name'], path.split('/')[1], status, duplicate, flags.empty? ? 'none' : flags.join(',')].join("\t")
    end
    FileUtils.mkdir_p('archive')
    File.write('archive/inventory.tsv', rows.join("\n") + "\n")
  end

  def self.plugins(packs)
    claude = { 'name' => 'ai-agent-skills-library', 'description' => 'Optional Markdown workflows for business, design, marketing and delivery.', 'owner' => { 'name' => 'New Minds Group' }, 'plugins' => [] }
    codex = { 'name' => claude['name'], 'interface' => { 'displayName' => 'AI Agent Skills Library' }, 'plugins' => [] }
    packs.each do |pack|
      name = pack.fetch('name')
      path = "./dist/plugins/#{name}"
      metadata = { 'name' => name, 'description' => pack.fetch('description'), 'version' => pack.fetch('release', '2.0.0'), 'author' => claude['owner'] }
      %w[claude codex].each do |app|
        dir = "#{path}/.#{app}-plugin"
        FileUtils.mkdir_p(dir)
        info = app == 'codex' ? metadata.merge('skills' => './skills/') : metadata
        File.write("#{dir}/plugin.json", GeneratedOutput.json(info) + "\n")
      end
      FileUtils.mkdir_p("#{path}/skills")
      pack.fetch('skills').each { |skill| FileUtils.cp_r("dist/skills/#{skill}", "#{path}/skills/") }
      claude['plugins'] << metadata.merge('source' => path)
      codex['plugins'] << { 'name' => name, 'source' => { 'source' => 'local', 'path' => path },
                            'policy' => { 'installation' => 'AVAILABLE', 'authentication' => 'ON_INSTALL' },
                            'category' => 'Productivity' }
    end
    FileUtils.mkdir_p('.agents/plugins')
    File.write('.agents/plugins/marketplace.json', GeneratedOutput.json(codex) + "\n")
    File.write('.claude-plugin/marketplace.json', GeneratedOutput.json(claude) + "\n")
  end
end
