// Hello World API.
//   PORT (default 8080): "/" returns the greeting; "/healthz" is for the probes and the load balancer.
//   METRICS_PORT (default 9091): "/metrics" for Prometheus. A separate port, so the load balancer,
//     which only forwards to PORT, never exposes it to the internet.
//   FAULT_ERROR_RATE (default 0): game-day switch. The share of "/" requests answered with a 500 on
//     purpose, to rehearse the error-budget alert. Off unless set.
const express = require('express');
const os = require('os');
const client = require('prom-client');

// Settings are checked at startup: a bad value stops the pod with a clear message.
function readPort(name, fallback) {
  const raw = process.env[name] || String(fallback);
  const port = Number(raw);
  if (!Number.isInteger(port) || port < 1 || port > 65535) {
    throw new Error(`${name} must be a port number (1-65535), got "${raw}"`);
  }
  return port;
}

function readRate(name) {
  const raw = process.env[name] || '0';
  const rate = Number(raw);
  if (Number.isNaN(rate) || rate < 0 || rate > 1) {
    throw new Error(`${name} must be between 0 and 1, got "${raw}"`);
  }
  return rate;
}

const PORT = readPort('PORT', 8080);
const METRICS_PORT = readPort('METRICS_PORT', 9091);
const FAULT_ERROR_RATE = readRate('FAULT_ERROR_RATE');

// Metrics: the Node.js process's own numbers, plus a counter and a timer for every answered request.
// "route" is the matched route ("/", "/healthz"), never the raw address, so the label values stay few.
const registry = new client.Registry();
client.collectDefaultMetrics({ register: registry });

const httpRequests = new client.Counter({
  name: 'http_requests_total',
  help: 'HTTP requests answered, by method, route and status code',
  labelNames: ['method', 'route', 'code'],
  registers: [registry],
});

const httpDuration = new client.Histogram({
  name: 'http_request_duration_seconds',
  help: 'Time taken to answer HTTP requests, in seconds',
  labelNames: ['method', 'route', 'code'],
  buckets: [0.005, 0.01, 0.025, 0.05, 0.1, 0.25, 0.5, 1, 2.5],
  registers: [registry],
});

const app = express();

app.use((req, res, next) => {
  const stopTimer = httpDuration.startTimer();
  res.on('finish', () => {
    const labels = {
      method: req.method,
      route: req.route ? req.route.path : 'unmatched',
      code: String(res.statusCode),
    };
    httpRequests.inc(labels);
    stopTimer(labels);
  });
  next();
});

app.get('/', (req, res) => {
  if (Math.random() < FAULT_ERROR_RATE) {
    res.status(500).send('Injected failure (game day)');
    return;
  }
  // The pod name shows which replica answered, which makes load balancing and scaling visible.
     res.send(`Hello, World! Deployed by Argo CD on Dec 27 (served by ${os.hostname()})`);
});
app.get('/healthz', (req, res) => {
  res.status(200).json({ status: 'ok' });
});

const metricsApp = express();

metricsApp.get('/metrics', async (req, res) => {
  try {
    const body = await registry.metrics();
    res.set('Content-Type', registry.contentType);
    res.send(body);
  } catch (err) {
    console.error('metrics collection failed:', err);
    res.status(500).send('metrics unavailable');
  }
});

// Express 5 hands a startup error (such as a port already in use) to the callback: stop on it.
function listen(expressApp, port, name) {
  return expressApp.listen(port, (err) => {
    if (err) {
      console.error(`${name} could not listen on ${port}: ${err.message}`);
      process.exit(1);
    }
    console.log(`${name} listening on ${port}`);
  });
}

const server = listen(app, PORT, 'app');
const metricsServer = listen(metricsApp, METRICS_PORT, 'metrics');

function closeServer(srv) {
  return new Promise((resolve) => srv.close(resolve));
}

// Kubernetes sends SIGTERM before it stops a pod: finish open requests on both ports, then exit.
process.on('SIGTERM', async () => {
  console.log('SIGTERM received, shutting down');
  await Promise.all([closeServer(server), closeServer(metricsServer)]);
  process.exit(0);
});
