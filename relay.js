// Binance public-market CORS relay (single file, no dependencies).
// Route:  /um/fapi/v1/...  -> https://fapi.binance.com/fapi/v1/...
//         /cm/dapi/v1/...  -> https://dapi.binance.com/dapi/v1/...
// Read-only public endpoints, no API key needed.
const http = require('http');

const TARGET = {
  um: 'https://fapi.binance.com',
  cm: 'https://dapi.binance.com',
};

const PORT = Number(process.env.PORT || 8080);

const server = http.createServer(async (req, res) => {
  res.setHeader('access-control-allow-origin', '*');
  res.setHeader('access-control-allow-headers', '*');
  res.setHeader('access-control-allow-methods', 'GET,OPTIONS');

  if (req.method === 'OPTIONS') {
    res.statusCode = 204;
    res.end();
    return;
  }

  if (req.url === '/' || req.url === '/health') {
    res.setHeader('content-type', 'application/json; charset=utf-8');
    res.statusCode = 200;
    res.end(JSON.stringify({ ok: true, ts: Date.now() }));
    return;
  }

  const match = (req.url || '').match(/^\/(um|cm)(\/.+)$/);
  if (!match) {
    res.statusCode = 404;
    res.setHeader('content-type', 'application/json; charset=utf-8');
    res.end(JSON.stringify({ error: 'use /um/... or /cm/...' }));
    return;
  }

  const upstream = TARGET[match[1]] + match[2];
  const ac = new AbortController();
  const timer = setTimeout(() => ac.abort(), 8000);
  try {
    const r = await fetch(upstream, {
      signal: ac.signal,
      headers: { 'user-agent': 'flow-radar-relay', accept: '*/*' },
    });
    const body = await r.text();
    res.statusCode = r.status;
    res.setHeader('content-type', 'application/json; charset=utf-8');
    res.end(body);
  } catch (err) {
    res.statusCode = 502;
    res.setHeader('content-type', 'application/json; charset=utf-8');
    res.end(JSON.stringify({ error: String(err && err.message || err) }));
  } finally {
    clearTimeout(timer);
  }
});

server.listen(PORT, () => console.log('flow radar relay listening on ' + PORT));
