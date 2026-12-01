require "nokogiri"
require "open-uri"
require "net/http"
require "openssl"

module Jekyll
  class GoogleScholarCitationsTag < Liquid::Tag
    def initialize(tag_name, params, tokens)
      super
      @scholar_id, @article_id = params.split
    end

    def render(context)
      scholar_id = context[@scholar_id]
      return "" if scholar_id.to_s.empty?

      profiles = context.registers[:site].data["google_scholar_profiles"] ||= {}
      counts = profiles[scholar_id] ||= fetch_counts(scholar_id)
      counts.fetch("#{scholar_id}:#{context[@article_id]}", "")
    end

    private

    def fetch_counts(scholar_id)
      query = URI.encode_www_form(user: scholar_id, hl: "en")
      url = "https://scholar.google.com/citations?#{query}"
      profile = URI.open(url, open_timeout: 5, read_timeout: 10) { |io| Nokogiri::HTML(io) }
      rows = profile.css("#gsc_a_b tr.gsc_a_tr")
      Jekyll.logger.warn("Google Scholar:", "No publication rows found for #{scholar_id}") if rows.empty?

      rows.each_with_object({}) do |row, counts|
        href = row.at_css("a.gsc_a_at")&.[]("href")
        count = row.at_css("a.gsc_a_ac")&.text.to_s.strip
        next unless href && count.match?(/\A(?:\d+|\d{1,3}(?:,\d{3})+)\z/)

        article = URI.decode_www_form(URI.parse(href).query.to_s).to_h["citation_for_view"]
        counts[article] = count.delete(",") if article
      end
    rescue OpenURI::HTTPError, SocketError, SystemCallError, IOError, Timeout::Error, OpenSSL::SSL::SSLError => e
      Jekyll.logger.warn("Google Scholar:", e.message)
      {}
    end
  end
end

Liquid::Template.register_tag("google_scholar_citations", Jekyll::GoogleScholarCitationsTag)
