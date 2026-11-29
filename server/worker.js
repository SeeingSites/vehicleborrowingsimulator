// Downtown Rampage multiplayer relay: one Durable Object per room code, up to 8 players.
// Clients send small JSON messages; the room stamps the sender id and forwards them
// to everyone else (or to one player when the message has "to").
const MAX_PLAYERS = 8;
const MAX_MSG = 1024;          // bytes
const MAX_RATE = 40;           // messages per second per player

export default {
  async fetch(req, env) {
    const url = new URL(req.url);
    const m = url.pathname.match(/^\/room\/([A-Za-z0-9]{4,8})$/);
    if (!m) return new Response("Downtown Rampage relay\n", { headers: { "content-type": "text/plain" } });
    if (req.headers.get("Upgrade") !== "websocket") return new Response("expected a websocket", { status: 426 });
    const room = env.ROOMS.get(env.ROOMS.idFromName(m[1].toUpperCase()));
    return room.fetch(req);
  },
};

export class Room {
  constructor(state) {
    this.state = state;
    this.rate = new Map();     // ws -> [window start ms, count]
  }

  async fetch() {
    const socks = this.state.getWebSockets();
    if (socks.length >= MAX_PLAYERS) return new Response("room full", { status: 403 });
    const used = new Set(socks.map((s) => (s.deserializeAttachment() || {}).id));
    let id = 1;
    while (used.has(id)) id++;
    const [client, server] = Object.values(new WebSocketPair());
    this.state.acceptWebSocket(server);
    server.serializeAttachment({ id });
    server.send(JSON.stringify({ t: "welcome", id, peers: [...used].filter(Boolean) }));
    this.broadcast(server, JSON.stringify({ t: "join", from: id }));
    return new Response(null, { status: 101, webSocket: client });
  }

  webSocketMessage(ws, msg) {
    if (typeof msg !== "string" || msg.length > MAX_MSG) return;
    const now = Date.now();
    const r = this.rate.get(ws) || [now, 0];
    if (now - r[0] > 1000) { r[0] = now; r[1] = 0; }
    if (++r[1] > MAX_RATE) return;
    this.rate.set(ws, r);
    let o;
    try { o = JSON.parse(msg); } catch { return; }
    if (typeof o !== "object" || o === null || typeof o.t !== "string") return;
    o.from = (ws.deserializeAttachment() || {}).id;
    const out = JSON.stringify(o);
    if (Number.isInteger(o.to)) {
      for (const s of this.state.getWebSockets()) if ((s.deserializeAttachment() || {}).id === o.to) s.send(out);
    } else {
      this.broadcast(ws, out);
    }
  }

  webSocketClose(ws) { this.leave(ws); }
  webSocketError(ws) { this.leave(ws); }

  leave(ws) {
    this.rate.delete(ws);
    const id = (ws.deserializeAttachment() || {}).id;
    this.broadcast(ws, JSON.stringify({ t: "leave", from: id }));
  }

  broadcast(except, s) {
    for (const w of this.state.getWebSockets()) if (w !== except) try { w.send(s); } catch {}
  }
}
