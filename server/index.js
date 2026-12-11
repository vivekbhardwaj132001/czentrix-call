// CZ Connect signalling server (plain WebSocket): checks the Firebase login,
// passes WebRTC messages between two users, and sends call notifications.
require('dotenv').config();
const express = require('express');
const http = require('http');
const { WebSocketServer } = require('ws');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp(); // uses the key file named in GOOGLE_APPLICATION_CREDENTIALS

const app = express();
app.get('/', (req, res) => res.send('CZ Connect server is running'));
// Health check: only says whether the key file exists, never its content.
app.get('/health', (req, res) =>
  res.json({ ok: true, keyFile: require('fs').existsSync(process.env.GOOGLE_APPLICATION_CREDENTIALS || '') }),
);

const server = http.createServer(app);
const wss = new WebSocketServer({ server }); // WebSocket on the same port as HTTP

const EVENTS = ['call', 'accept', 'reject', 'end', 'offer', 'answer', 'ice', 'video', 'mic'];
const online = new Map(); // uid -> Set of open sockets (a user can be on two phones)

wss.on('connection', (ws) => {
  console.log('socket connected');
  // The first message must be { token }. Nothing else is accepted before the login is verified.
  ws.once('message', async (raw) => {
    try {
      const user = await getAuth().verifyIdToken(JSON.parse(raw).token);
      ws.uid = user.uid;
      ws.name = user.name || 'Someone';
    } catch (e) {
      console.log('login failed:', e.code || e.message);
      // Tell the app clearly, then close. (Some hosts' proxies drop the close code, so the message is the reliable signal.)
      ws.send(JSON.stringify({ type: 'unauthorized' }));
      return ws.close(4001, 'unauthorized');
    }
    if (!online.has(ws.uid)) online.set(ws.uid, new Set());
    online.get(ws.uid).add(ws);

    ws.on('message', (raw) => {
      let msg;
      try {
        msg = JSON.parse(raw);
      } catch (e) {
        return; // ignore text that is not JSON
      }
      if (!EVENTS.includes(msg.type) || typeof msg.to !== 'string') return; // ignore bad messages
      // Forward to the other user. "from" and "name" come from the verified token, so nobody can fake them.
      sendTo(msg.to, { ...msg, from: ws.uid, name: ws.name });
      if (msg.type === 'call') sendCallNotification(ws, msg).catch(console.error);
    });

    ws.on('close', () => online.get(ws.uid)?.delete(ws));
  });

  ws.isAlive = true;
  ws.on('pong', () => (ws.isAlive = true));
});

function sendTo(uid, msg) {
  for (const socket of online.get(uid) ?? []) socket.send(JSON.stringify(msg));
}

// Every 30 s: ping every socket and drop the ones that did not answer the last ping (dead connections).
setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.isAlive) {
      ws.terminate();
      continue;
    }
    ws.isAlive = false;
    ws.ping();
  }
}, 30000);

async function sendCallNotification(ws, { to, video }) {
  const doc = await getFirestore().collection('tokens').doc(to).get();
  const token = doc.get('token');
  if (!token) return;
  await getMessaging().send({
    token,
    notification: { title: `Incoming ${video ? 'video' : 'voice'} call`, body: `${ws.name} is calling you` },
    // 'from' is reserved by FCM. sentAt lets the app ignore an old notification (missed call).
    data: { callerId: ws.uid, name: ws.name, video: String(!!video), sentAt: String(Date.now()) },
    android: { priority: 'high', ttl: 30000 }, // a call notification is useless after 30 s
    apns: { headers: { 'apns-expiration': String(Math.floor(Date.now() / 1000) + 30) }, payload: { aps: { sound: 'default' } } },
  });
}

const PORT = process.env.PORT || 3000;
server.listen(PORT, () => console.log(`Server listening on ${PORT}`));
