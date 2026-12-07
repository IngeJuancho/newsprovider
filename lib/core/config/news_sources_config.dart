class NewsSourceChannel {
  final String id;
  final String name;
  final String url;
  final String defaultCategoryId;

  const NewsSourceChannel({
    required this.id,
    required this.name,
    required this.url,
    required this.defaultCategoryId,
  });
}

class NewsSourcesConfig {
  NewsSourcesConfig._();

  static const List<NewsSourceChannel> defaultChannels = [
    NewsSourceChannel(
      id: 'bbc_mundo',
      name: 'BBC Mundo',
      url: 'https://feeds.bbci.co.uk/mundo/rss.xml',
      defaultCategoryId: 'geopolitics',
    ),
    NewsSourceChannel(
      id: 'elpais_economia',
      name: 'El País Economía',
      url: 'https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/section/economia/portada',
      defaultCategoryId: 'markets',
    ),
    NewsSourceChannel(
      id: 'france24_es',
      name: 'France 24',
      url: 'https://www.france24.com/es/rss',
      defaultCategoryId: 'geopolitics',
    ),
    NewsSourceChannel(
      id: 'bbc_business',
      name: 'BBC Business',
      url: 'https://feeds.bbci.co.uk/news/business/rss.xml',
      defaultCategoryId: 'economy',
    ),
    NewsSourceChannel(
      id: 'dw_espanol',
      name: 'Deutsche Welle (DW)',
      url: 'https://rss.dw.com/xml/rss-sp-all',
      defaultCategoryId: 'geopolitics',
    ),
    NewsSourceChannel(
      id: 'yahoo_finance',
      name: 'Yahoo Finance',
      url: 'https://feeds.finance.yahoo.com/rss/2.0/headline?s=^GSPC,NVDA,AAPL,TSLA,MSFT&region=US&lang=en-US',
      defaultCategoryId: 'markets',
    ),
    NewsSourceChannel(
      id: 'cnbc_markets',
      name: 'CNBC Markets',
      url: 'https://search.cnbc.com/rs/search/combinedcms/view.xml?partnerId=wrss01&id=10000664',
      defaultCategoryId: 'markets',
    ),
    NewsSourceChannel(
      id: 'investing_es',
      name: 'Investing.com Español',
      url: 'https://es.investing.com/rss/news.rss',
      defaultCategoryId: 'markets',
    ),
    NewsSourceChannel(
      id: 'expansion_mx',
      name: 'Expansión Economía',
      url: 'https://expansion.mx/rss/economia',
      defaultCategoryId: 'economy',
    ),
    NewsSourceChannel(
      id: 'bbc_world',
      name: 'BBC World',
      url: 'https://feeds.bbci.co.uk/news/world/rss.xml',
      defaultCategoryId: 'geopolitics',
    ),
    NewsSourceChannel(
      id: 'bbc_tech',
      name: 'BBC Technology',
      url: 'https://feeds.bbci.co.uk/news/technology/rss.xml',
      defaultCategoryId: 'tech',
    ),
    NewsSourceChannel(
      id: 'elpais_tech',
      name: 'El País Tecnología',
      url: 'https://feeds.elpais.com/mrss-s/pages/ep/site/elpais.com/section/tecnologia/portada',
      defaultCategoryId: 'tech',
    ),
    NewsSourceChannel(
      id: 'techcrunch',
      name: 'TechCrunch',
      url: 'https://techcrunch.com/feed/',
      defaultCategoryId: 'tech',
    ),
    NewsSourceChannel(
      id: 'xataka',
      name: 'Xataka',
      url: 'https://www.xataka.com/feedburner.xml',
      defaultCategoryId: 'tech',
    ),
    NewsSourceChannel(
      id: 'oilprice',
      name: 'OilPrice Energy',
      url: 'https://oilprice.com/rss/main',
      defaultCategoryId: 'energy',
    ),
    NewsSourceChannel(
      id: 'nyt_business',
      name: 'NYT Business',
      url: 'https://rss.nytimes.com/services/xml/rss/nyt/Business.xml',
      defaultCategoryId: 'economy',
    ),
    NewsSourceChannel(
      id: 'nyt_tech',
      name: 'NYT Technology',
      url: 'https://rss.nytimes.com/services/xml/rss/nyt/Technology.xml',
      defaultCategoryId: 'tech',
    ),
  ];
}
