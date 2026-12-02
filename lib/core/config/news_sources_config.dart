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
  ];
}
