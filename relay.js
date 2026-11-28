// 甯佸畨琛屾儏涓浆锛圢ode.js锛屽崟鏂囦欢锛?// 鐢ㄦ硶锛歯ode node-relay.js锛堥粯璁?8080 绔彛锛屽彲鐢?PORT 瑕嗙洊锛?// 璺敱锛?um/fapi/v1/xxx -> https://fapi.binance.com/fapi/v1/xxx
//       /cm/dapi/v1/xxx -> https://dapi.binance.com/dapi/v1/xxx
// 鍙浆鍙戝彧璇诲叕寮€琛屾儏锛屼笉闇€瑕?API Key銆?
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
  const match = (req.url || '').match(/^\/(um|cm)(\/.*)$/);
  if (!match) {
    res.statusCode = 400;
    res.setHeader('content-type', 'text/plain; charset=utf-8');
    res.end('flow-radar relay: use /um/... or /cm/...');
    return;
  }
  const upstream = TARGET[match[1]] + match[2];
  try {
    const r = await fetch(upstream, { headers: { 'user-agent': 'flow-radar-relay' } });
    const body = await r.text();
    res.statusCode = r.status;
    res.setHeader('content-type', 'application/json; charset=utf-8');
    res.end(body);
  } catch (err) {
    res.statusCode = 502;
    res.setHeader('content-type', 'text/plain; charset=utf-8');
    res.end('upstream error: ' + String(err));
  }
});

server.listen(PORT, () => console.log('flow radar relay listening on ' + PORT));
