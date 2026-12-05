export interface Env {
  DB: D1Database;
  ADMIN_API_KEY: string;
}

interface EntityTagPayload {
  id: string;
  name: string;
  type: string;
  symbol?: string | null;
  icon?: string | null;
  marketChangePercent?: number | null;
}

interface ArticlePayload {
  id: string;
  title: string;
  summary: string;
  content?: string | null;
  url: string;
  imageUrl?: string | null;
  publishedAt: string;
  sourceName: string;
  sourceIconUrl?: string | null;
  tags?: EntityTagPayload[];
  category?: string | null;
  isHero?: boolean;
  isBreaking?: boolean;
  visualQuality?: number;
  hasValidImage?: boolean;
  imageExtractionLevel?: number;
  recommendationScore?: number;
  semanticSimilarity?: number;
  feedBucket?: string;
  discoveredByQuery?: string | null;
}

interface SyncFeedRequest {
  generatedAt?: string;
  topTopics?: string[];
  totalPositiveEvents?: number;
  totalNegativeEvents?: number;
  articles: ArticlePayload[];
}

interface SignalInput {
  deviceId?: string;
  signalType?: string;
  articleId?: string;
  title?: string;
  summary?: string;
  eventType?: string;
  dwellTimeSec?: number;
  tags?: string[];
  searchQuery?: string | null;
  preferredCountries?: string[];
  preferredCompanies?: string[];
  timestamp?: string;
}

interface ArticleRow {
  id: string;
  title: string;
  summary: string;
  content: string | null;
  url: string;
  image_url: string | null;
  published_at: string;
  source_name: string;
  source_icon_url: string | null;
  tags_json: string;
  category: string;
  is_hero: number;
  is_breaking: number;
  visual_quality: number;
  has_valid_image: number;
  image_extraction_level: number;
  score: number;
  semantic_similarity: number;
  feed_bucket: string;
  discovered_by_query: string | null;
  updated_at: string;
}

interface SignalRow {
  id: number;
  device_id: string;
  signal_type: string;
  article_id: string;
  title: string;
  summary: string;
  event_type: string;
  dwell_time_sec: number;
  tags_json: string;
  search_query: string | null;
  preferred_countries_json: string;
  preferred_companies_json: string;
  timestamp: string;
  processed: number;
}

const CORS_HEADERS: Record<string, string> = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      ...CORS_HEADERS,
    },
  });
}

function safeParseJson<T>(raw: string | null | undefined, fallback: T): T {
  if (!raw) return fallback;
  try {
    return JSON.parse(raw) as T;
  } catch {
    return fallback;
  }
}

function authorizeAdmin(request: Request, env: Env): Response | null {
  const configuredKey = (env.ADMIN_API_KEY || '').trim();
  if (!configuredKey) {
    return jsonResponse({ error: 'Server missing ADMIN_API_KEY configuration' }, 500);
  }
  const authHeader = request.headers.get('Authorization') || '';
  if (!authHeader.startsWith('Bearer ')) {
    return jsonResponse({ error: 'Missing Bearer token' }, 401);
  }
  const token = authHeader.slice('Bearer '.length).trim();
  if (token !== configuredKey) {
    return jsonResponse({ error: 'Invalid API key' }, 401);
  }
  return null;
}

function deriveCategory(article: ArticlePayload): string {
  if (article.category && article.category.trim().length > 0) {
    return article.category.trim().toLowerCase();
  }
  const tags = article.tags ?? [];
  const catTag = tags.find((t) => t.type === 'category' && t.name?.trim());
  if (catTag) {
    return catTag.name.trim().toLowerCase();
  }
  return 'general';
}

function mapArticleRowToJson(row: ArticleRow) {
  return {
    id: row.id,
    title: row.title,
    summary: row.summary,
    content: row.content,
    url: row.url,
    imageUrl: row.image_url,
    publishedAt: row.published_at,
    sourceName: row.source_name,
    sourceIconUrl: row.source_icon_url,
    tags: safeParseJson<EntityTagPayload[]>(row.tags_json, []),
    category: row.category,
    isHero: row.is_hero === 1,
    isBreaking: row.is_breaking === 1,
    visualQuality: Number(row.visual_quality ?? 0),
    hasValidImage: row.has_valid_image === 1,
    imageExtractionLevel: Number(row.image_extraction_level ?? 4),
    recommendationScore: Number(row.score ?? 0),
    semanticSimilarity: Number(row.semantic_similarity ?? 0),
    feedBucket: row.feed_bucket || 'exploitation',
    discoveredByQuery: row.discovered_by_query,
  };
}

async function handleGetFeed(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const categoryParam = (url.searchParams.get('category') || '').trim().toLowerCase();
  const limitRaw = Number.parseInt(url.searchParams.get('limit') || '60', 10);
  const limit = Number.isFinite(limitRaw) ? Math.min(Math.max(limitRaw, 1), 200) : 60;

  const hasCategoryFilter = categoryParam.length > 0 && categoryParam !== 'all';

  const articlesStmt = hasCategoryFilter
    ? env.DB.prepare(
        `SELECT * FROM articles
         WHERE is_active = 1 AND LOWER(category) = ?
         ORDER BY score DESC, published_at DESC
         LIMIT ?`
      ).bind(categoryParam, limit)
    : env.DB.prepare(
        `SELECT * FROM articles
         WHERE is_active = 1
         ORDER BY score DESC, published_at DESC
         LIMIT ?`
      ).bind(limit);

  const metaStmt = env.DB.prepare(
    `SELECT key, value FROM feed_meta WHERE key IN ('generatedAt', 'topTopics')`
  );

  const [articlesRes, metaRes] = await Promise.all([
    articlesStmt.all<ArticleRow>(),
    metaStmt.all<{ key: string; value: string }>(),
  ]);

  const metaMap = new Map<string, string>();
  for (const row of metaRes.results ?? []) {
    metaMap.set(row.key, row.value);
  }

  const articles = (articlesRes.results ?? []).map(mapArticleRowToJson);
  const topTopics = safeParseJson<string[]>(metaMap.get('topTopics'), []);
  const generatedAt = metaMap.get('generatedAt') || new Date().toISOString();

  return jsonResponse({
    generatedAt,
    totalArticles: articles.length,
    topTopics,
    articles,
  });
}

async function handleGetProfile(env: Env): Promise<Response> {
  const res = await env.DB.prepare(
    `SELECT key, value FROM feed_meta WHERE key IN ('generatedAt', 'topTopics', 'totalPositiveEvents', 'totalNegativeEvents')`
  ).all<{ key: string; value: string }>();

  const meta = new Map<string, string>();
  for (const row of res.results ?? []) {
    meta.set(row.key, row.value);
  }

  return jsonResponse({
    totalPositiveEvents: Number.parseInt(meta.get('totalPositiveEvents') || '0', 10) || 0,
    totalNegativeEvents: Number.parseInt(meta.get('totalNegativeEvents') || '0', 10) || 0,
    topTopics: safeParseJson<string[]>(meta.get('topTopics'), []),
    updatedAt: meta.get('generatedAt') || '',
  });
}

async function handlePostSignals(request: Request, env: Env): Promise<Response> {
  let body: unknown;
  try {
    body = await request.json();
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  const events: SignalInput[] = Array.isArray(body)
    ? (body as SignalInput[])
    : typeof body === 'object' && body !== null && Array.isArray((body as { events?: unknown }).events)
      ? ((body as { events: SignalInput[] }).events)
      : [body as SignalInput];

  if (events.length === 0) {
    return jsonResponse({ error: 'No signal events provided' }, 400);
  }

  const insertStmt = env.DB.prepare(
    `INSERT INTO user_signals (
      device_id, signal_type, article_id, title, summary, event_type, dwell_time_sec,
      tags_json, search_query, preferred_countries_json, preferred_companies_json,
      timestamp, processed
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 0)`
  );

  const nowIso = new Date().toISOString();
  const batchStmts = events.map((ev) => {
    const deviceId = String(ev.deviceId || 'default').trim() || 'default';
    const signalType = (ev.signalType || (ev.searchQuery ? 'search' : 'interaction')).trim();
    const eventType = (ev.eventType || (signalType === 'search' ? 'search' : 'open')).trim();
    return insertStmt.bind(
      deviceId,
      signalType,
      String(ev.articleId || ''),
      String(ev.title || ''),
      String(ev.summary || ''),
      eventType,
      Number(ev.dwellTimeSec ?? 0),
      JSON.stringify(Array.isArray(ev.tags) ? ev.tags : []),
      ev.searchQuery ? String(ev.searchQuery).trim() : null,
      JSON.stringify(Array.isArray(ev.preferredCountries) ? ev.preferredCountries : []),
      JSON.stringify(Array.isArray(ev.preferredCompanies) ? ev.preferredCompanies : []),
      String(ev.timestamp || nowIso)
    );
  });

  await env.DB.batch(batchStmts);
  return jsonResponse({ ok: true, inserted: batchStmts.length }, 201);
}

async function handleSyncFeed(request: Request, env: Env): Promise<Response> {
  const authError = authorizeAdmin(request, env);
  if (authError) return authError;

  let payload: SyncFeedRequest;
  try {
    payload = (await request.json()) as SyncFeedRequest;
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400);
  }

  if (!payload || !Array.isArray(payload.articles)) {
    return jsonResponse({ error: 'Missing articles array' }, 400);
  }

  const syncTimestamp = new Date().toISOString();
  const generatedAt = payload.generatedAt || syncTimestamp;
  const topTopics = Array.isArray(payload.topTopics) ? payload.topTopics : [];

  const upsertArticleStmt = env.DB.prepare(
    `INSERT OR REPLACE INTO articles (
      id, title, summary, content, url, image_url, published_at, source_name,
      source_icon_url, tags_json, category, is_hero, is_breaking,
      visual_quality, has_valid_image, image_extraction_level, score,
      semantic_similarity, feed_bucket, discovered_by_query, updated_at, is_active
    ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 1)`
  );

  const statements: D1PreparedStatement[] = payload.articles.map((a) =>
    upsertArticleStmt.bind(
      String(a.id),
      String(a.title || ''),
      String(a.summary || ''),
      a.content ?? null,
      String(a.url || ''),
      a.imageUrl ?? null,
      String(a.publishedAt || syncTimestamp),
      String(a.sourceName || 'Global Pulse'),
      a.sourceIconUrl ?? null,
      JSON.stringify(Array.isArray(a.tags) ? a.tags : []),
      deriveCategory(a),
      a.isHero ? 1 : 0,
      a.isBreaking ? 1 : 0,
      Number(a.visualQuality ?? 0),
      a.hasValidImage ? 1 : 0,
      Number(a.imageExtractionLevel ?? 4),
      Number(a.recommendationScore ?? 0),
      Number(a.semanticSimilarity ?? 0),
      String(a.feedBucket || 'exploitation'),
      a.discoveredByQuery ?? null,
      syncTimestamp
    )
  );

  // Archive older articles instead of deleting them immediately (searchable via /api/search),
  // and purge only entries older than 14 days to keep D1 compact.
  const cutoffIso = new Date(Date.now() - 14 * 24 * 60 * 60 * 1000).toISOString();
  statements.push(
    env.DB.prepare(`UPDATE articles SET is_active = 0 WHERE updated_at != ?`).bind(syncTimestamp)
  );
  statements.push(
    env.DB.prepare(`DELETE FROM articles WHERE is_active = 0 AND updated_at < ?`).bind(cutoffIso)
  );

  const upsertMetaStmt = env.DB.prepare(
    `INSERT OR REPLACE INTO feed_meta (key, value) VALUES (?, ?)`
  );
  statements.push(upsertMetaStmt.bind('generatedAt', generatedAt));
  statements.push(upsertMetaStmt.bind('topTopics', JSON.stringify(topTopics)));
  if (typeof payload.totalPositiveEvents === 'number') {
    statements.push(
      upsertMetaStmt.bind('totalPositiveEvents', String(payload.totalPositiveEvents))
    );
  }
  if (typeof payload.totalNegativeEvents === 'number') {
    statements.push(
      upsertMetaStmt.bind('totalNegativeEvents', String(payload.totalNegativeEvents))
    );
  }

  await env.DB.batch(statements);
  return jsonResponse({
    ok: true,
    syncedArticles: payload.articles.length,
    generatedAt,
  });
}

async function handleGetPendingSignals(request: Request, env: Env): Promise<Response> {
  const authError = authorizeAdmin(request, env);
  if (authError) return authError;

  const url = new URL(request.url);
  const deviceId = (url.searchParams.get('deviceId') || '').trim();

  const res = deviceId
    ? await env.DB.prepare(
        `SELECT * FROM user_signals WHERE processed = 0 AND device_id = ? ORDER BY timestamp ASC, id ASC`
      )
        .bind(deviceId)
        .all<SignalRow>()
    : await env.DB.prepare(
        `SELECT * FROM user_signals WHERE processed = 0 ORDER BY timestamp ASC, id ASC`
      ).all<SignalRow>();

  const rows = res.results ?? [];
  const searchCounts: Record<string, number> = {};
  let preferredCountries: string[] = [];
  let preferredCompanies: string[] = [];
  const interactions: Array<{
    articleId: string;
    title: string;
    summary: string;
    eventType: string;
    dwellTimeSec: number;
    timestamp: string;
    tags: string[];
  }> = [];

  let maxId = 0;
  for (const row of rows) {
    if (row.id > maxId) maxId = row.id;

    const countries = safeParseJson<string[]>(row.preferred_countries_json, []);
    if (countries.length > 0) preferredCountries = countries;

    const companies = safeParseJson<string[]>(row.preferred_companies_json, []);
    if (companies.length > 0) preferredCompanies = companies;

    if (row.signal_type === 'search' || (row.search_query && row.search_query.trim().length > 0)) {
      const q = (row.search_query || '').trim();
      if (q.length > 0) {
        searchCounts[q] = (searchCounts[q] || 0) + 1;
      }
    }

    if (row.signal_type === 'interaction' && row.article_id.trim().length > 0) {
      interactions.push({
        articleId: row.article_id,
        title: row.title,
        summary: row.summary,
        eventType: row.event_type,
        dwellTimeSec: Number(row.dwell_time_sec ?? 0),
        timestamp: row.timestamp,
        tags: safeParseJson<string[]>(row.tags_json, []),
      });
    }
  }

  if (maxId > 0) {
    await env.DB.prepare(
      `UPDATE user_signals SET processed = 1 WHERE processed = 0 AND id <= ?`
    )
      .bind(maxId)
      .run();
  }

  return jsonResponse({
    pendingCount: rows.length,
    searchCounts,
    preferredCountries,
    preferredCompanies,
    interactions,
    updatedAt: new Date().toISOString(),
  });
}

async function handleSearchArchive(request: Request, env: Env): Promise<Response> {
  const url = new URL(request.url);
  const q = (url.searchParams.get('q') || '').trim();
  const limitRaw = Number.parseInt(url.searchParams.get('limit') || '30', 10);
  const limit = Number.isFinite(limitRaw) ? Math.min(Math.max(limitRaw, 1), 100) : 30;

  if (q.length < 2) {
    return jsonResponse({ query: q, totalArticles: 0, articles: [] });
  }

  const pattern = `%${q}%`;
  const res = await env.DB.prepare(
    `SELECT * FROM articles
     WHERE title LIKE ? OR summary LIKE ? OR source_name LIKE ? OR tags_json LIKE ?
     ORDER BY is_active DESC, published_at DESC, score DESC
     LIMIT ?`
  )
    .bind(pattern, pattern, pattern, pattern, limit)
    .all<ArticleRow>();

  const articles = (res.results ?? []).map(mapArticleRowToJson);
  return jsonResponse({
    query: q,
    totalArticles: articles.length,
    articles,
  });
}

async function handleGetQuotes(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const rawSymbols = (url.searchParams.get('symbols') || '').trim();
  const symbols = Array.from(
    new Set(
      rawSymbols
        .split(',')
        .map((s) => s.trim().toUpperCase())
        .filter((s) => /^[A-Z0-9.\-=^]{1,15}$/.test(s))
    )
  ).slice(0, 20);

  if (symbols.length === 0) {
    return jsonResponse({ quotes: {} });
  }

  const cache = caches.default;
  const cacheKey = new Request(
    `${url.origin}/api/quotes?symbols=${symbols.slice().sort().join(',')}`,
    { method: 'GET' }
  );
  const cachedResp = await cache.match(cacheKey);
  if (cachedResp) {
    return cachedResp;
  }

  const quotes: Record<string, number> = {};
  await Promise.all(
    symbols.map(async (sym) => {
      try {
        const resp = await fetch(
          `https://query1.finance.yahoo.com/v8/finance/chart/${encodeURIComponent(sym)}?range=1d&interval=1d`,
          {
            headers: {
              'User-Agent': 'Mozilla/5.0 (compatible; NewsProviderWorker/1.0)',
              Accept: 'application/json',
            },
          }
        );
        if (!resp.ok) return;
        const data = (await resp.json()) as {
          chart?: {
            result?: Array<{
              meta?: {
                regularMarketPrice?: number;
                chartPreviousClose?: number;
                previousClose?: number;
              };
            }>;
          };
        };
        const meta = data?.chart?.result?.[0]?.meta;
        const price = meta?.regularMarketPrice;
        const prev = meta?.chartPreviousClose ?? meta?.previousClose;
        if (typeof price === 'number' && typeof prev === 'number' && prev > 0) {
          quotes[sym] = Number((((price - prev) / prev) * 100).toFixed(2));
        }
      } catch {
        // Ignore single-symbol failures
      }
    })
  );

  const response = new Response(JSON.stringify({ quotes }), {
    status: 200,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'public, max-age=180',
      ...CORS_HEADERS,
    },
  });
  await cache.put(cacheKey, response.clone());
  return response;
}

function isSafePublicUrl(target: URL): boolean {
  if (target.protocol !== 'http:' && target.protocol !== 'https:') return false;
  const host = target.hostname.toLowerCase();
  if (
    host === 'localhost' ||
    host === '127.0.0.1' ||
    host === '::1' ||
    host.endsWith('.local') ||
    host.startsWith('10.') ||
    host.startsWith('192.168.') ||
    /^172\.(1[6-9]|2\d|3[0-1])\./.test(host)
  ) {
    return false;
  }
  return true;
}

async function handleImageProxy(request: Request): Promise<Response> {
  const url = new URL(request.url);
  const rawTarget = (url.searchParams.get('url') || '').trim();
  if (!rawTarget) {
    return jsonResponse({ error: 'Missing url parameter' }, 400);
  }

  let target: URL;
  try {
    target = new URL(rawTarget);
  } catch {
    return jsonResponse({ error: 'Invalid url' }, 400);
  }

  if (!isSafePublicUrl(target)) {
    return jsonResponse({ error: 'Forbidden host' }, 403);
  }

  const upstream = await fetch(target.toString(), {
    headers: {
      'User-Agent':
        'Mozilla/5.0 (Linux; Android 13; Pixel 7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      Accept: 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
      Referer: `${target.origin}/`,
    },
  });

  if (!upstream.ok) {
    return new Response(null, { status: upstream.status, headers: CORS_HEADERS });
  }

  const contentType = upstream.headers.get('Content-Type') || 'image/jpeg';
  if (!contentType.toLowerCase().startsWith('image/')) {
    return jsonResponse({ error: 'Upstream is not an image' }, 415);
  }

  return new Response(upstream.body, {
    status: 200,
    headers: {
      'Content-Type': contentType,
      'Cache-Control': 'public, max-age=86400',
      ...CORS_HEADERS,
    },
  });
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    if (request.method === 'OPTIONS') {
      return new Response(null, { status: 204, headers: CORS_HEADERS });
    }

    const url = new URL(request.url);
    const path = url.pathname;

    try {
      if (request.method === 'GET' && path === '/api/feed') {
        return await handleGetFeed(request, env);
      }
      if (request.method === 'GET' && path === '/api/search') {
        return await handleSearchArchive(request, env);
      }
      if (request.method === 'GET' && path === '/api/quotes') {
        return await handleGetQuotes(request);
      }
      if (request.method === 'GET' && path === '/api/image') {
        return await handleImageProxy(request);
      }
      if (request.method === 'GET' && path === '/api/profile') {
        return await handleGetProfile(env);
      }
      if (request.method === 'POST' && path === '/api/signals') {
        return await handlePostSignals(request, env);
      }
      if (request.method === 'POST' && path === '/api/sync-feed') {
        return await handleSyncFeed(request, env);
      }
      if (request.method === 'GET' && path === '/api/signals/pending') {
        return await handleGetPendingSignals(request, env);
      }
      if (request.method === 'GET' && path === '/health') {
        return jsonResponse({ status: 'ok', service: 'newsprovider-worker' });
      }
      return jsonResponse({ error: 'Not Found' }, 404);
    } catch (err) {
      const message = err instanceof Error ? err.message : 'Internal Server Error';
      return jsonResponse({ error: message }, 500);
    }
  },
};
